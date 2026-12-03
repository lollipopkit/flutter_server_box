//! SSH asymmetric crypto over FFI: key exchange, signatures, and the key
//! encryption KDF.
//!
//! **Why.** The record cipher next door runs on every packet; these run once
//! per connection. What makes them worth moving anyway is that each is a single
//! synchronous call on the isolate drawing frames, and a call is either inside
//! one frame's budget or it is not — `verify` for an ECDSA host key is 3.7 ms
//! in Dart, and a 120 Hz frame is 8.3. Totals over a launch were the wrong way
//! to look at it.
//!
//! Key exchange is a second reason. dartssh2 keeps x25519 off the UI isolate by
//! running it in `Isolate.run`, twice per handshake — so ten servers connecting
//! at launch spawn twenty isolates to hide 0.3 ms of work each. At native
//! speed there is nothing left to hide and the isolates can go.
//!
//! **What is deliberately not here: RSA.** Not for lack of a crate, but because
//! the pure-Rust `rsa` crate has no stable release and carries RUSTSEC-2023-0071
//! — a timing sidechannel in exactly the private-key operation signing would
//! use, unpatched — while the party able to time our signature is the server we
//! are authenticating to. pointycastle's RSA is not constant-time either, so
//! this is not a claim that Dart is safer; it is that swapping one
//! non-constant-time implementation for another that is also unreleased and
//! has a filed advisory buys nothing. A constant-time RSA means a BoringSSL
//! -backed crate and a C toolchain on five targets, which is a separate
//! decision from making the app draw frames on time. The seam makes it a
//! change to this file when it is taken.
//!
//! **Shapes come from the wire, not from the crates.** SSH names curves
//! `nistp256`, hands Ed25519 private keys over as a 64-byte seed-and-public
//! blob, and carries ECDSA signatures as a separate `r` and `s`. Converting at
//! this boundary keeps the Dart side from having to know what any crate wanted.

use ed25519_dalek::{Signer as _, Verifier as _};
use ml_dsa::{
    EncodedVerifyingKey, Keypair as _, MlDsa44, Seed as MlDsaSeed, Signature as MlDsaSignature,
    SigningKey as MlDsaSigningKey, VerifyingKey as MlDsaVerifyingKey,
};
use ml_kem::{
    Ciphertext as MlKemCiphertext, Decapsulate as _, DecapsulationKey as MlKemDecapsulationKey,
    Encapsulate as _, EncapsulationKey as MlKemEncapsulationKey, Kem as _, Key as MlKemKey,
    KeyExport as _, MlKem1024, MlKem768, Seed as MlKemSeed,
};
use p256::elliptic_curve::sec1::ToSec1Point as _;
use sntrup_kem::kem::{
    Ciphertext as SntrupCiphertext, DecapsulationKey as SntrupDecapsulationKey,
    EncapsulationKey as SntrupEncapsulationKey, Key as SntrupKey, Sntrup761Params,
    TryKeyInit as _,
};
use zeroize::{Zeroize as _, Zeroizing};

/// One end of an elliptic-curve Diffie-Hellman key exchange on a NIST curve:
/// fixed-width big-endian private scalar and uncompressed SEC1 public point
/// (`0x04 || X || Y`).
pub struct EcdhKeyPair {
    pub private_key: Vec<u8>,
    pub public_key: Vec<u8>,
}

/// One end of a key exchange: the scalar to keep and the point to send.
pub struct X25519KeyPair {
    pub private_key: Vec<u8>,
    pub public_key: Vec<u8>,
}

/// An ML-KEM-768 keypair: the 64-byte seed decapsulation key and the 1184-byte
/// encapsulation (public) key.
pub struct MlKem768KeyPair {
    pub decapsulation_key: Vec<u8>,
    pub encapsulation_key: Vec<u8>,
}

/// Output of ML-KEM-768 encapsulation: 1088-byte ciphertext and 32-byte shared
/// secret.
pub struct MlKem768Encapsulation {
    pub ciphertext: Vec<u8>,
    pub shared_secret: Vec<u8>,
}

/// An ML-KEM-1024 keypair: the 64-byte seed decapsulation key and the
/// 1568-byte encapsulation (public) key.
pub struct MlKem1024KeyPair {
    pub decapsulation_key: Vec<u8>,
    pub encapsulation_key: Vec<u8>,
}

/// Output of ML-KEM-1024 encapsulation: 1568-byte ciphertext and 32-byte shared
/// secret.
pub struct MlKem1024Encapsulation {
    pub ciphertext: Vec<u8>,
    pub shared_secret: Vec<u8>,
}

/// A Streamlined NTRU Prime 761 keypair: the 1763-byte decapsulation key and
/// the 1158-byte encapsulation (public) key.
pub struct Sntrup761KeyPair {
    pub decapsulation_key: Vec<u8>,
    pub encapsulation_key: Vec<u8>,
}

/// Output of Streamlined NTRU Prime 761 encapsulation: 1039-byte ciphertext
/// and 32-byte shared secret.
pub struct Sntrup761Encapsulation {
    pub ciphertext: Vec<u8>,
    pub shared_secret: Vec<u8>,
}

/// An ECDSA signature as SSH carries it — two fixed-width big-endian integers.
///
/// Fixed width, not minimal: `r` and `s` are the curve's field size, which is
/// what the crates produce and what the Dart side re-encodes as mpints. A
/// minimal encoding here would make that re-encoding guess where the number
/// started.
pub struct EcdsaSignature {
    pub r: Vec<u8>,
    pub s: Vec<u8>,
}

/// A fresh x25519 keypair.
///
/// The scalar comes from the operating system, not from a seed this is given:
/// a key exchange private key that a caller could choose is a key exchange an
/// attacker could replay.
#[flutter_rust_bridge::frb(sync)]
pub fn x25519_keypair() -> X25519KeyPair {
    let secret = x25519_dalek::StaticSecret::random();
    let public = x25519_dalek::PublicKey::from(&secret);
    X25519KeyPair {
        private_key: secret.to_bytes().to_vec(),
        public_key: public.as_bytes().to_vec(),
    }
}

/// The shared secret for `private_key` against the peer's `peer_public_key`.
///
/// An all-zero result means the peer sent a low-order point, which is a peer
/// trying to force a known secret rather than a peer with a bad key. Refused
/// here so that no caller has to remember to check.
#[flutter_rust_bridge::frb(sync)]
pub fn x25519_shared_secret(
    private_key: Vec<u8>,
    peer_public_key: Vec<u8>,
) -> Result<Vec<u8>, String> {
    let secret = x25519_dalek::StaticSecret::from(to_array32(&private_key, "x25519 private key")?);
    let peer = x25519_dalek::PublicKey::from(to_array32(&peer_public_key, "x25519 public key")?);
    let shared = secret.diffie_hellman(&peer);
    if !shared.was_contributory() {
        return Err("x25519 peer sent a low-order point".into());
    }
    Ok(shared.as_bytes().to_vec())
}

/// Signs `message` with an SSH Ed25519 private key.
///
/// `private_key` is the 64-byte blob OpenSSH stores: a 32-byte seed followed by
/// the public key it expands to. Only the seed is a secret and only the seed is
/// used; the rest is re-derived, which also means a blob whose halves disagree
/// signs correctly rather than silently producing a signature nothing accepts.
#[flutter_rust_bridge::frb(sync)]
pub fn ed25519_sign(private_key: Vec<u8>, message: Vec<u8>) -> Result<Vec<u8>, String> {
    if private_key.len() != 64 && private_key.len() != 32 {
        return Err(format!(
            "ed25519 private key is 32 or 64 bytes, got {}",
            private_key.len()
        ));
    }
    let seed = to_array32(&private_key[..32], "ed25519 seed")?;
    let key = ed25519_dalek::SigningKey::from_bytes(&seed);
    Ok(key.sign(&message).to_bytes().to_vec())
}

/// Whether `signature` is [`message`] signed by `public_key`.
///
/// `false` for a malformed key or signature as much as for a wrong one: a
/// caller asking whether to trust a host has one question, and answering
/// "the signature was the wrong length" through a different channel is how a
/// malformed signature ends up treated as a passing one.
#[flutter_rust_bridge::frb(sync)]
pub fn ed25519_verify(public_key: Vec<u8>, message: Vec<u8>, signature: Vec<u8>) -> bool {
    let Ok(key_bytes) = to_array32(&public_key, "") else {
        return false;
    };
    let Ok(key) = ed25519_dalek::VerifyingKey::from_bytes(&key_bytes) else {
        return false;
    };
    let Ok(sig_bytes) = <[u8; 64]>::try_from(signature.as_slice()) else {
        return false;
    };
    key.verify(&message, &ed25519_dalek::Signature::from_bytes(&sig_bytes))
        .is_ok()
}

/// Signs `message` with an SSH ECDSA private key on `curve`.
///
/// `curve` is the SSH name — `nistp256`, `nistp384`, `nistp521` — and picks the
/// hash with it, as RFC 5656 ties the two together. `private_key` is the
/// scalar, big-endian, at the curve's field width.
///
/// The signature is deterministic (RFC 6979) where dartssh2's is randomized.
/// Both are ECDSA and either verifies against the same public key, but it does
/// mean the two implementations produce different bytes for one input — a test
/// comparing them has to cross-verify rather than compare.
#[flutter_rust_bridge::frb(sync)]
pub fn ecdsa_sign(
    curve: String,
    private_key: Vec<u8>,
    message: Vec<u8>,
) -> Result<EcdsaSignature, String> {
    match curve.as_str() {
        "nistp256" => {
            use p256::ecdsa::signature::Signer;
            let key = p256::ecdsa::SigningKey::from_slice(&private_key)
                .map_err(|e| format!("nistp256 private key: {e}"))?;
            let sig: p256::ecdsa::Signature = key.sign(&message);
            Ok(split_rs(sig.to_bytes().as_slice()))
        }
        "nistp384" => {
            use p384::ecdsa::signature::Signer;
            let key = p384::ecdsa::SigningKey::from_slice(&private_key)
                .map_err(|e| format!("nistp384 private key: {e}"))?;
            let sig: p384::ecdsa::Signature = key.sign(&message);
            Ok(split_rs(sig.to_bytes().as_slice()))
        }
        "nistp521" => {
            use p521::ecdsa::signature::Signer;
            let key = p521::ecdsa::SigningKey::from_slice(&private_key)
                .map_err(|e| format!("nistp521 private key: {e}"))?;
            let sig: p521::ecdsa::Signature = key.sign(&message);
            Ok(split_rs(sig.to_bytes().as_slice()))
        }
        other => Err(format!("unsupported curve: {other}")),
    }
}

/// Whether `r`/`s` is `message` signed by `public_key` on `curve`.
///
/// `public_key` is the uncompressed SEC1 point SSH puts on the wire, `0x04`
/// prefix included. `false` for anything malformed, for the reason
/// [`ed25519_verify`] gives.
#[flutter_rust_bridge::frb(sync)]
pub fn ecdsa_verify(
    curve: String,
    public_key: Vec<u8>,
    message: Vec<u8>,
    r: Vec<u8>,
    s: Vec<u8>,
) -> bool {
    match curve.as_str() {
        "nistp256" => {
            use p256::ecdsa::signature::Verifier;
            let (Ok(key), Some(sig)) = (
                p256::ecdsa::VerifyingKey::from_sec1_bytes(&public_key),
                join_rs::<32>(&r, &s).and_then(|b| p256::ecdsa::Signature::from_slice(&b).ok()),
            ) else {
                return false;
            };
            key.verify(&message, &sig).is_ok()
        }
        "nistp384" => {
            use p384::ecdsa::signature::Verifier;
            let (Ok(key), Some(sig)) = (
                p384::ecdsa::VerifyingKey::from_sec1_bytes(&public_key),
                join_rs::<48>(&r, &s).and_then(|b| p384::ecdsa::Signature::from_slice(&b).ok()),
            ) else {
                return false;
            };
            key.verify(&message, &sig).is_ok()
        }
        "nistp521" => {
            use p521::ecdsa::signature::Verifier;
            let (Ok(key), Some(sig)) = (
                p521::ecdsa::VerifyingKey::from_sec1_bytes(&public_key),
                join_rs::<66>(&r, &s).and_then(|b| p521::ecdsa::Signature::from_slice(&b).ok()),
            ) else {
                return false;
            };
            key.verify(&message, &sig).is_ok()
        }
        _ => false,
    }
}

/// The `bcrypt_pbkdf` OpenSSH keys an encrypted private key with.
///
/// Deliberately slow, and staying so: `rounds` comes out of the key file and is
/// not this function's to choose. What changes is only how fast *this* app
/// walks the same rounds — an attacker was never running the Dart one.
#[flutter_rust_bridge::frb(sync)]
pub fn bcrypt_pbkdf(
    passphrase: Vec<u8>,
    salt: Vec<u8>,
    rounds: u32,
    output_len: u32,
) -> Result<Vec<u8>, String> {
    let mut out = vec![0u8; output_len as usize];
    bcrypt_pbkdf::bcrypt_pbkdf(&passphrase, &salt, rounds, &mut out)
        .map_err(|e| format!("bcrypt_pbkdf: {e}"))?;
    Ok(out)
}

/// A fresh ephemeral ECDH keypair on a NIST curve (`nistp256`, `nistp384`,
/// `nistp521`).
///
/// The scalar is drawn from the OS CSPRNG and returned as fixed-width
/// big-endian bytes (32/48/66); the public key is the uncompressed SEC1 point
/// (`0x04 || X || Y`: 65/97/133 bytes).
#[flutter_rust_bridge::frb(sync)]
pub fn ecdh_keypair(curve: String) -> Result<EcdhKeyPair, String> {
    match curve.as_str() {
        "nistp256" => {
            use p256::elliptic_curve::Generate as _;
            let secret = p256::SecretKey::generate();
            let public = secret.public_key().to_sec1_point(false);
            let raw_priv = Zeroizing::new(secret.to_bytes());
            Ok(EcdhKeyPair {
                private_key: raw_priv.to_vec(),
                public_key: public.as_bytes().to_vec(),
            })
        }
        "nistp384" => {
            use p384::elliptic_curve::Generate as _;
            let secret = p384::SecretKey::generate();
            let public = secret.public_key().to_sec1_point(false);
            let raw_priv = Zeroizing::new(secret.to_bytes());
            Ok(EcdhKeyPair {
                private_key: raw_priv.to_vec(),
                public_key: public.as_bytes().to_vec(),
            })
        }
        "nistp521" => {
            use p521::elliptic_curve::Generate as _;
            let secret = p521::SecretKey::generate();
            let public = secret.public_key().to_sec1_point(false);
            let raw_priv = Zeroizing::new(secret.to_bytes());
            Ok(EcdhKeyPair {
                private_key: raw_priv.to_vec(),
                public_key: public.as_bytes().to_vec(),
            })
        }
        other => Err(format!("unsupported curve: {other}")),
    }
}

/// Computes the fixed-width big-endian ECDH shared secret on `curve`
/// (`nistp256`: 32 bytes, `nistp384`: 48 bytes, `nistp521`: 66 bytes).
///
/// Accepts both uncompressed (`0x04 || X || Y`) and compressed (`0x02`/`0x03 || X`)
/// SEC1 peer public keys, rejecting the point at infinity and off-curve points
/// per RFC 5656 and RFC 10042.
#[flutter_rust_bridge::frb(sync)]
pub fn ecdh_shared_secret(
    curve: String,
    private_key: Vec<u8>,
    peer_public_key: Vec<u8>,
) -> Result<Vec<u8>, String> {
    let private_key = Zeroizing::new(private_key);
    match curve.as_str() {
        "nistp256" => {
            let secret = p256::SecretKey::from_slice(&private_key)
                .map_err(|e| format!("nistp256 private key: {e}"))?;
            let peer = p256::PublicKey::from_sec1_bytes(&peer_public_key)
                .map_err(|e| format!("nistp256 peer public key: {e}"))?;
            let shared = p256::ecdh::diffie_hellman(secret.to_nonzero_scalar(), peer.as_affine());
            Ok(shared.raw_secret_bytes().to_vec())
        }
        "nistp384" => {
            let secret = p384::SecretKey::from_slice(&private_key)
                .map_err(|e| format!("nistp384 private key: {e}"))?;
            let peer = p384::PublicKey::from_sec1_bytes(&peer_public_key)
                .map_err(|e| format!("nistp384 peer public key: {e}"))?;
            let shared = p384::ecdh::diffie_hellman(secret.to_nonzero_scalar(), peer.as_affine());
            Ok(shared.raw_secret_bytes().to_vec())
        }
        "nistp521" => {
            let secret = p521::SecretKey::from_slice(&private_key)
                .map_err(|e| format!("nistp521 private key: {e}"))?;
            let peer = p521::PublicKey::from_sec1_bytes(&peer_public_key)
                .map_err(|e| format!("nistp521 peer public key: {e}"))?;
            let shared = p521::ecdh::diffie_hellman(secret.to_nonzero_scalar(), peer.as_affine());
            Ok(shared.raw_secret_bytes().to_vec())
        }
        other => Err(format!("unsupported curve: {other}")),
    }
}

macro_rules! mlkem_ops {
    (
        $param:ty,
        $label:literal,
        $ek_len:literal,
        $ct_len:literal,
        $keypair_fn:ident,
        $encap_fn:ident,
        $decap_fn:ident
    ) => {
        fn $keypair_fn() -> Result<(Vec<u8>, Vec<u8>), String> {
            let (dk, ek) = <$param>::generate_keypair();
            let seed = Zeroizing::new(
                dk.to_seed()
                    .ok_or_else(|| format!("{} keypair did not yield a seed", $label))?,
            );
            Ok((seed.as_slice().to_vec(), ek.to_bytes().as_slice().to_vec()))
        }

        fn $encap_fn(encapsulation_key: &[u8]) -> Result<(Vec<u8>, Vec<u8>), String> {
            let ek_arr =
                MlKemKey::<MlKemEncapsulationKey<$param>>::try_from(encapsulation_key).map_err(
                    |_| {
                        format!(
                            "{} encapsulation key is {} bytes, got {}",
                            $label,
                            $ek_len,
                            encapsulation_key.len()
                        )
                    },
                )?;
            let ek = MlKemEncapsulationKey::<$param>::new(&ek_arr)
                .map_err(|_| format!("invalid {} encapsulation key", $label))?;
            let (ct, ss) = ek.encapsulate();
            let ss = Zeroizing::new(ss);
            Ok((ct.as_slice().to_vec(), ss.as_slice().to_vec()))
        }

        fn $decap_fn(mut decapsulation_key: Vec<u8>, ciphertext: &[u8]) -> Result<Vec<u8>, String> {
            let seed_res = MlKemSeed::try_from(decapsulation_key.as_slice())
                .map(Zeroizing::new)
                .map_err(|_| {
                    format!(
                        "{} decapsulation key seed is 64 bytes, got {}",
                        $label,
                        decapsulation_key.len()
                    )
                });
            decapsulation_key.zeroize();
            let seed = seed_res?;
            let ct = MlKemCiphertext::<$param>::try_from(ciphertext).map_err(|_| {
                format!(
                    "{} ciphertext is {} bytes, got {}",
                    $label,
                    $ct_len,
                    ciphertext.len()
                )
            })?;
            let dk = MlKemDecapsulationKey::<$param>::from_seed(*seed);
            let ss = Zeroizing::new(dk.decapsulate(&ct));
            Ok(ss.as_slice().to_vec())
        }
    };
}

mlkem_ops!(
    MlKem768,
    "ml-kem-768",
    1184,
    1088,
    mlkem768_keypair_inner,
    mlkem768_encapsulate_inner,
    mlkem768_decapsulate_inner
);
mlkem_ops!(
    MlKem1024,
    "ml-kem-1024",
    1568,
    1568,
    mlkem1024_keypair_inner,
    mlkem1024_encapsulate_inner,
    mlkem1024_decapsulate_inner
);

/// Generates a fresh FIPS 203 ML-KEM-768 keypair from the OS CSPRNG.
///
/// Stores the 64-byte FIPS 203 seed as `decapsulation_key` and exports the
/// 1184-byte `encapsulation_key`.
#[flutter_rust_bridge::frb(sync)]
pub fn mlkem768_keypair() -> Result<MlKem768KeyPair, String> {
    let (decapsulation_key, encapsulation_key) = mlkem768_keypair_inner()?;
    Ok(MlKem768KeyPair {
        decapsulation_key,
        encapsulation_key,
    })
}

/// Encapsulates a fresh 32-byte shared secret to a 1184-byte FIPS 203
/// ML-KEM-768 `encapsulation_key`.
#[flutter_rust_bridge::frb(sync)]
pub fn mlkem768_encapsulate(
    encapsulation_key: Vec<u8>,
) -> Result<MlKem768Encapsulation, String> {
    let (ciphertext, shared_secret) = mlkem768_encapsulate_inner(&encapsulation_key)?;
    Ok(MlKem768Encapsulation {
        ciphertext,
        shared_secret,
    })
}

/// Decapsulates a 1088-byte FIPS 203 ML-KEM-768 `ciphertext` with the 64-byte
/// `decapsulation_key` seed returned by [`mlkem768_keypair`].
#[flutter_rust_bridge::frb(sync)]
pub fn mlkem768_decapsulate(
    decapsulation_key: Vec<u8>,
    ciphertext: Vec<u8>,
) -> Result<Vec<u8>, String> {
    mlkem768_decapsulate_inner(decapsulation_key, &ciphertext)
}

/// Generates a fresh FIPS 203 ML-KEM-1024 keypair from the OS CSPRNG.
///
/// Stores the 64-byte FIPS 203 seed as `decapsulation_key` and exports the
/// 1568-byte `encapsulation_key`.
#[flutter_rust_bridge::frb(sync)]
pub fn mlkem1024_keypair() -> Result<MlKem1024KeyPair, String> {
    let (decapsulation_key, encapsulation_key) = mlkem1024_keypair_inner()?;
    Ok(MlKem1024KeyPair {
        decapsulation_key,
        encapsulation_key,
    })
}

/// Encapsulates a fresh 32-byte shared secret to a 1568-byte FIPS 203
/// ML-KEM-1024 `encapsulation_key`.
#[flutter_rust_bridge::frb(sync)]
pub fn mlkem1024_encapsulate(
    encapsulation_key: Vec<u8>,
) -> Result<MlKem1024Encapsulation, String> {
    let (ciphertext, shared_secret) = mlkem1024_encapsulate_inner(&encapsulation_key)?;
    Ok(MlKem1024Encapsulation {
        ciphertext,
        shared_secret,
    })
}

/// Decapsulates a 1568-byte FIPS 203 ML-KEM-1024 `ciphertext` with the 64-byte
/// `decapsulation_key` seed returned by [`mlkem1024_keypair`].
#[flutter_rust_bridge::frb(sync)]
pub fn mlkem1024_decapsulate(
    decapsulation_key: Vec<u8>,
    ciphertext: Vec<u8>,
) -> Result<Vec<u8>, String> {
    mlkem1024_decapsulate_inner(decapsulation_key, &ciphertext)
}

/// Generates a fresh Streamlined NTRU Prime 761 keypair from the OS CSPRNG.
///
/// Returns the 1763-byte `decapsulation_key` and 1158-byte `encapsulation_key`.
#[flutter_rust_bridge::frb(sync)]
pub fn sntrup761_keypair() -> Sntrup761KeyPair {
    let (dk, ek) = Sntrup761Params::generate_keypair();
    let dk_bytes = Zeroizing::new(dk.to_bytes());
    Sntrup761KeyPair {
        decapsulation_key: dk_bytes.as_slice().to_vec(),
        encapsulation_key: ek.to_bytes().as_slice().to_vec(),
    }
}

/// Encapsulates a fresh 32-byte shared secret to a 1158-byte Streamlined NTRU
/// Prime 761 `encapsulation_key`.
#[flutter_rust_bridge::frb(sync)]
pub fn sntrup761_encapsulate(
    encapsulation_key: Vec<u8>,
) -> Result<Sntrup761Encapsulation, String> {
    let ek_arr = SntrupKey::<SntrupEncapsulationKey<Sntrup761Params>>::try_from(
        encapsulation_key.as_slice(),
    )
            .map_err(|_| {
                format!(
                    "sntrup761 encapsulation key is 1158 bytes, got {}",
                    encapsulation_key.len()
                )
            })?;
    let ek = SntrupEncapsulationKey::<Sntrup761Params>::new(&ek_arr)
        .map_err(|_| "invalid sntrup761 encapsulation key".to_string())?;
    let (ct, ss) = ek.encapsulate();
    let ss = Zeroizing::new(ss);
    Ok(Sntrup761Encapsulation {
        ciphertext: ct.as_slice().to_vec(),
        shared_secret: ss.as_slice().to_vec(),
    })
}

/// Decapsulates a 1039-byte Streamlined NTRU Prime 761 `ciphertext` with the
/// 1763-byte `decapsulation_key`.
#[flutter_rust_bridge::frb(sync)]
pub fn sntrup761_decapsulate(
    mut decapsulation_key: Vec<u8>,
    ciphertext: Vec<u8>,
) -> Result<Vec<u8>, String> {
    let dk_res = SntrupKey::<SntrupDecapsulationKey<Sntrup761Params>>::try_from(
        decapsulation_key.as_slice(),
    )
            .map(Zeroizing::new)
            .map_err(|_| {
                format!(
                    "sntrup761 decapsulation key is 1763 bytes, got {}",
                    decapsulation_key.len()
                )
            });
    decapsulation_key.zeroize();
    let dk_arr = dk_res?;
    let dk = SntrupDecapsulationKey::<Sntrup761Params>::new(&dk_arr)
        .map_err(|_| "invalid sntrup761 decapsulation key".to_string())?;
    let ct = SntrupCiphertext::<Sntrup761Params>::try_from(ciphertext.as_slice()).map_err(|_| {
        format!(
            "sntrup761 ciphertext is 1039 bytes, got {}",
            ciphertext.len()
        )
    })?;
    let ss = Zeroizing::new(dk.decapsulate(&ct));
    Ok(ss.as_slice().to_vec())
}

/// Derives the 1312-byte FIPS 204 ML-DSA-44 public (verifying) key from a
/// 32-byte `seed`.
#[flutter_rust_bridge::frb(sync)]
pub fn mldsa44_public_key_from_seed(mut seed: Vec<u8>) -> Result<Vec<u8>, String> {
    let seed_res = MlDsaSeed::try_from(seed.as_slice())
        .map(Zeroizing::new)
        .map_err(|_| format!("ml-dsa-44 seed is 32 bytes, got {}", seed.len()));
    seed.zeroize();
    let seed_arr = seed_res?;
    let sk = MlDsaSigningKey::<MlDsa44>::from_seed(&seed_arr);
    Ok(sk.verifying_key().encode().as_slice().to_vec())
}

/// Signs `message` with `context` under FIPS 204 ML-DSA-44 (hedged signing)
/// using the key expanded from a 32-byte `seed`, returning the 2420-byte
/// signature.
#[flutter_rust_bridge::frb(sync)]
pub fn mldsa44_sign(
    mut seed: Vec<u8>,
    message: Vec<u8>,
    context: Vec<u8>,
) -> Result<Vec<u8>, String> {
    let seed_res = MlDsaSeed::try_from(seed.as_slice())
        .map(Zeroizing::new)
        .map_err(|_| format!("ml-dsa-44 seed is 32 bytes, got {}", seed.len()));
    seed.zeroize();
    let seed_arr = seed_res?;
    if context.len() > 255 {
        return Err(format!(
            "ml-dsa-44 context must be at most 255 bytes, got {}",
            context.len()
        ));
    }
    let sk = MlDsaSigningKey::<MlDsa44>::from_seed(&seed_arr);
    let sig = sk
        .expanded_key()
        .sign_randomized(&message, &context, &mut ml_dsa::common::getrandom::SysRng)
        .map_err(|_| "ml-dsa-44 signing failed".to_string())?;
    Ok(sig.encode().as_slice().to_vec())
}

/// Whether `signature` (2420 bytes) is a valid FIPS 204 ML-DSA-44 signature
/// over `message` with `context` under `public_key` (1312 bytes).
///
/// Malformed inputs answer `false`, matching [`ed25519_verify`].
#[flutter_rust_bridge::frb(sync)]
pub fn mldsa44_verify(
    public_key: Vec<u8>,
    message: Vec<u8>,
    context: Vec<u8>,
    signature: Vec<u8>,
) -> bool {
    if context.len() > 255 {
        return false;
    }
    let Ok(pk_arr) = EncodedVerifyingKey::<MlDsa44>::try_from(public_key.as_slice()) else {
        return false;
    };
    let Ok(sig) = MlDsaSignature::<MlDsa44>::try_from(signature.as_slice()) else {
        return false;
    };
    let vk = MlDsaVerifyingKey::<MlDsa44>::decode(&pk_arr);
    vk.verify_with_context(&message, &context, &sig)
}

fn to_array32(bytes: &[u8], what: &str) -> Result<[u8; 32], String> {
    <[u8; 32]>::try_from(bytes).map_err(|_| format!("{what} is 32 bytes, got {}", bytes.len()))
}

/// Halves a fixed-width `r || s` into the two integers SSH sends separately.
fn split_rs(bytes: &[u8]) -> EcdsaSignature {
    let half = bytes.len() / 2;
    EcdsaSignature {
        r: bytes[..half].to_vec(),
        s: bytes[half..].to_vec(),
    }
}

/// Rejoins `r` and `s` into the fixed-width form the crates parse.
///
/// Left-pads each: SSH carries them as mpints, so a value with leading zero
/// bytes arrives short, and a caller that stripped a sign byte can arrive one
/// long. Anything that still will not fit is not a signature.
fn join_rs<const HALF: usize>(r: &[u8], s: &[u8]) -> Option<Vec<u8>> {
    let mut out = vec![0u8; HALF * 2];
    for (src, dst) in [(r, 0), (s, HALF)] {
        let src = match src.len() {
            n if n > HALF => {
                if src[..n - HALF].iter().any(|&b| b != 0) {
                    return None;
                }
                &src[n - HALF..]
            }
            _ => src,
        };
        out[dst + HALF - src.len()..dst + HALF].copy_from_slice(src);
    }
    Some(out)
}

#[cfg(test)]
mod tests {
    use super::*;

    fn hex(s: &str) -> Vec<u8> {
        (0..s.len())
            .step_by(2)
            .map(|i| u8::from_str_radix(&s[i..i + 2], 16).unwrap())
            .collect()
    }

    /// RFC 7748 section 6.1.
    #[test]
    fn x25519_matches_the_rfc_vector() {
        let alice_priv = hex("77076d0a7318a57d3c16c17251b26645df4c2f87ebc0992ab177fba51db92c2a");
        let bob_pub = hex("de9edb7d7b7dc1b4d35b61c2ece435373f8343c85b78674dadfc7e146f882b4f");
        assert_eq!(
            x25519_shared_secret(alice_priv, bob_pub).unwrap(),
            hex("4a5d9d5ba4ce2de1728e3bf480350f25e07e21c947d19e3376f09b3c1e161742")
        );
    }

    #[test]
    fn x25519_both_sides_reach_the_same_secret() {
        let a = x25519_keypair();
        let b = x25519_keypair();
        assert_eq!(
            x25519_shared_secret(a.private_key.clone(), b.public_key.clone()).unwrap(),
            x25519_shared_secret(b.private_key, a.public_key).unwrap()
        );
        assert_ne!(a.private_key, vec![0u8; 32]);
    }

    /// A peer that sends a low-order point is choosing the secret for both
    /// sides. Refusing is the whole reason `was_contributory` is checked.
    #[test]
    fn x25519_refuses_a_low_order_point() {
        let a = x25519_keypair();
        assert!(x25519_shared_secret(a.private_key, vec![0u8; 32]).is_err());
    }

    /// RFC 8032 section 7.1, TEST 1.
    #[test]
    fn ed25519_matches_the_rfc_vector() {
        let seed = hex("9d61b19deffd5a60ba844af492ec2cc44449c5697b326919703bac031cae7f60");
        let public = hex("d75a980182b10ab7d54bfed3c964073a0ee172f3daa62325af021a68f707511a");
        let sig = ed25519_sign(seed.clone(), vec![]).unwrap();
        assert_eq!(
            sig,
            hex(
                "e5564300c360ac729086e2cc806e828a84877f1eb8e5d974d873e065224901555f\
                 b8821590a33bacc61e39701cf9b46bd25bf5f0595bbe24655141438e7a100b"
            )
        );
        assert!(ed25519_verify(public, vec![], sig));
    }

    /// OpenSSH stores seed and public key together; only the seed is used.
    #[test]
    fn ed25519_accepts_the_64_byte_openssh_blob() {
        let seed = hex("9d61b19deffd5a60ba844af492ec2cc44449c5697b326919703bac031cae7f60");
        let public = hex("d75a980182b10ab7d54bfed3c964073a0ee172f3daa62325af021a68f707511a");
        let mut blob = seed.clone();
        blob.extend_from_slice(&public);
        assert_eq!(
            ed25519_sign(blob, b"hello".to_vec()).unwrap(),
            ed25519_sign(seed, b"hello".to_vec()).unwrap()
        );
    }

    #[test]
    fn ed25519_rejects_a_tampered_signature() {
        let seed = vec![3u8; 32];
        let msg = b"authenticate me".to_vec();
        let mut sig = ed25519_sign(seed.clone(), msg.clone()).unwrap();
        let public = {
            let key = ed25519_dalek::SigningKey::from_bytes(&to_array32(&seed, "").unwrap());
            key.verifying_key().to_bytes().to_vec()
        };
        assert!(ed25519_verify(public.clone(), msg.clone(), sig.clone()));

        sig[0] ^= 1;
        assert!(!ed25519_verify(public.clone(), msg.clone(), sig.clone()));

        let mut other = msg.clone();
        other[0] ^= 1;
        sig[0] ^= 1;
        assert!(!ed25519_verify(public, other, sig));
    }

    /// Malformed input answers `false`, not an error on another channel.
    #[test]
    fn ed25519_rejects_malformed_input() {
        assert!(!ed25519_verify(vec![0; 31], vec![], vec![0; 64]));
        assert!(!ed25519_verify(vec![0; 32], vec![], vec![0; 63]));
        assert!(!ed25519_verify(vec![], vec![], vec![]));
    }

    fn ecdsa_public(curve: &str, private_key: &[u8]) -> Vec<u8> {
        // `false` asks for the uncompressed point, which is what SSH sends.
        match curve {
            "nistp256" => p256::ecdsa::SigningKey::from_slice(private_key)
                .unwrap()
                .verifying_key()
                .to_sec1_point(false)
                .as_bytes()
                .to_vec(),
            "nistp384" => p384::ecdsa::SigningKey::from_slice(private_key)
                .unwrap()
                .verifying_key()
                .to_sec1_point(false)
                .as_bytes()
                .to_vec(),
            "nistp521" => p521::ecdsa::SigningKey::from_slice(private_key)
                .unwrap()
                .verifying_key()
                .to_sec1_point(false)
                .as_bytes()
                .to_vec(),
            _ => unreachable!(),
        }
    }

    #[test]
    fn ecdsa_round_trips_on_every_curve() {
        for (curve, width) in [("nistp256", 32), ("nistp384", 48), ("nistp521", 66)] {
            let mut priv_key = vec![0u8; width];
            priv_key[width - 1] = 9; // a small, valid scalar
            let public = ecdsa_public(curve, &priv_key);
            let msg = b"authenticate me".to_vec();

            let sig = ecdsa_sign(curve.into(), priv_key.clone(), msg.clone()).unwrap();
            assert_eq!(sig.r.len(), width, "{curve} r width");
            assert_eq!(sig.s.len(), width, "{curve} s width");
            assert!(
                ecdsa_verify(curve.into(), public.clone(), msg.clone(), sig.r.clone(), sig.s.clone()),
                "{curve}"
            );

            let mut tampered = sig.r.clone();
            tampered[width - 1] ^= 1;
            assert!(
                !ecdsa_verify(curve.into(), public.clone(), msg.clone(), tampered, sig.s.clone()),
                "{curve} tampered r"
            );

            let mut other = msg.clone();
            other[0] ^= 1;
            assert!(
                !ecdsa_verify(curve.into(), public, other, sig.r, sig.s),
                "{curve} wrong message"
            );
        }
    }

    #[test]
    fn ecdsa_refuses_an_unknown_curve() {
        assert!(ecdsa_sign("nistp192".into(), vec![0; 24], vec![]).is_err());
        assert!(!ecdsa_verify("nistp192".into(), vec![], vec![], vec![], vec![]));
    }

    /// SSH carries r and s as mpints, so a value with leading zeroes arrives
    /// short and one that kept a sign byte arrives long. Both have to land in
    /// the same place, and anything that genuinely does not fit must not.
    #[test]
    fn joining_r_and_s_handles_mpint_widths() {
        assert_eq!(join_rs::<4>(&[1, 2], &[3]).unwrap(), vec![0, 0, 1, 2, 0, 0, 0, 3]);
        assert_eq!(join_rs::<2>(&[0, 1, 2], &[3, 4]).unwrap(), vec![1, 2, 3, 4]);
        assert!(join_rs::<2>(&[9, 1, 2], &[3, 4]).is_none());
    }

    /// OpenBSD's own vector, as carried by the bcrypt-pbkdf crate's tests.
    #[test]
    fn bcrypt_pbkdf_matches_the_openbsd_vector() {
        assert_eq!(
            bcrypt_pbkdf(b"password".to_vec(), b"salt".to_vec(), 4, 32).unwrap(),
            hex("5bbf0cc293587f1c3635555c27796598d47e579071bf427e9d8fbe842aba34d9")
        );
    }

    #[test]
    fn mlkem768_encap_decap_round_trips() {
        let kp = mlkem768_keypair().unwrap();
        assert_eq!(kp.decapsulation_key.len(), 64);
        assert_eq!(kp.encapsulation_key.len(), 1184);

        let enc = mlkem768_encapsulate(kp.encapsulation_key).unwrap();
        assert_eq!(enc.ciphertext.len(), 1088);
        assert_eq!(enc.shared_secret.len(), 32);

        let decap = mlkem768_decapsulate(kp.decapsulation_key, enc.ciphertext).unwrap();
        assert_eq!(decap, enc.shared_secret);
    }

    #[test]
    fn mlkem768_rejects_bad_lengths() {
        assert!(mlkem768_encapsulate(vec![0u8; 100]).is_err());
        assert!(mlkem768_decapsulate(vec![0u8; 32], vec![0u8; 1088]).is_err());
        assert!(mlkem768_decapsulate(vec![0u8; 64], vec![0u8; 100]).is_err());
    }

    #[test]
    fn ecdh_round_trips_on_every_curve_and_rejects_bad_points() {
        for (curve, priv_len, pub_len) in [
            ("nistp256", 32, 65),
            ("nistp384", 48, 97),
            ("nistp521", 66, 133),
        ] {
            let a = ecdh_keypair(curve.into()).unwrap();
            let b = ecdh_keypair(curve.into()).unwrap();
            assert_eq!(a.private_key.len(), priv_len, "{curve} priv len");
            assert_eq!(a.public_key.len(), pub_len, "{curve} pub len");
            assert_eq!(a.public_key[0], 0x04, "{curve} uncompressed prefix");

            let ab = ecdh_shared_secret(
                curve.into(),
                a.private_key.clone(),
                b.public_key.clone(),
            )
            .unwrap();
            let ba = ecdh_shared_secret(
                curve.into(),
                b.private_key.clone(),
                a.public_key.clone(),
            )
            .unwrap();
            assert_eq!(ab.len(), priv_len, "{curve} secret len");
            assert_eq!(ab, ba, "{curve} shared secret agreement");

            // Compressed SEC1 peer key must also be accepted (RFC 10042 §2.3).
            let mut compressed = vec![if b.public_key[pub_len - 1] & 1 == 1 { 0x03 } else { 0x02 }];
            compressed.extend_from_slice(&b.public_key[1..1 + priv_len]);
            let ab_compressed = ecdh_shared_secret(
                curve.into(),
                a.private_key.clone(),
                compressed,
            )
            .unwrap();
            assert_eq!(ab_compressed, ab, "{curve} compressed peer key");

            // Reject identity point, zero scalar, and off-curve point.
            assert!(ecdh_shared_secret(curve.into(), a.private_key.clone(), vec![0x00]).is_err());
            let mut bad_pub = b.public_key.clone();
            bad_pub[pub_len - 1] ^= 1;
            assert!(ecdh_shared_secret(curve.into(), a.private_key, bad_pub).is_err());
            assert!(ecdh_shared_secret(curve.into(), vec![0u8; priv_len], b.public_key).is_err());
        }
        assert!(ecdh_keypair("nistp192".into()).is_err());
        assert!(ecdh_shared_secret("nistp192".into(), vec![1; 24], vec![4; 49]).is_err());
    }

    #[test]
    fn mlkem1024_encap_decap_round_trips() {
        let kp = mlkem1024_keypair().unwrap();
        assert_eq!(kp.decapsulation_key.len(), 64);
        assert_eq!(kp.encapsulation_key.len(), 1568);

        let enc = mlkem1024_encapsulate(kp.encapsulation_key).unwrap();
        assert_eq!(enc.ciphertext.len(), 1568);
        assert_eq!(enc.shared_secret.len(), 32);

        let decap = mlkem1024_decapsulate(kp.decapsulation_key, enc.ciphertext).unwrap();
        assert_eq!(decap, enc.shared_secret);
    }

    #[test]
    fn mlkem1024_rejects_bad_lengths() {
        assert!(mlkem1024_encapsulate(vec![0u8; 100]).is_err());
        assert!(mlkem1024_decapsulate(vec![0u8; 32], vec![0u8; 1568]).is_err());
        assert!(mlkem1024_decapsulate(vec![0u8; 64], vec![0u8; 100]).is_err());
    }

    #[test]
    fn sntrup761_encap_decap_round_trips_and_implicitly_rejects() {
        let kp = sntrup761_keypair();
        assert_eq!(kp.decapsulation_key.len(), 1763);
        assert_eq!(kp.encapsulation_key.len(), 1158);

        let enc = sntrup761_encapsulate(kp.encapsulation_key).unwrap();
        assert_eq!(enc.ciphertext.len(), 1039);
        assert_eq!(enc.shared_secret.len(), 32);

        let decap =
            sntrup761_decapsulate(kp.decapsulation_key.clone(), enc.ciphertext.clone()).unwrap();
        assert_eq!(decap, enc.shared_secret);

        // Tampered ciphertext triggers implicit rejection: still 32 bytes, not equal.
        let mut bad_ct = enc.ciphertext;
        bad_ct[0] ^= 1;
        let bad_decap = sntrup761_decapsulate(kp.decapsulation_key, bad_ct).unwrap();
        assert_eq!(bad_decap.len(), 32);
        assert_ne!(bad_decap, enc.shared_secret);
    }

    #[test]
    fn sntrup761_rejects_bad_lengths() {
        assert!(sntrup761_encapsulate(vec![0u8; 100]).is_err());
        assert!(sntrup761_decapsulate(vec![0u8; 100], vec![0u8; 1039]).is_err());
        assert!(sntrup761_decapsulate(vec![0u8; 1763], vec![0u8; 100]).is_err());
    }

    #[test]
    fn mldsa44_sign_verify_with_context_round_trips() {
        let seed = vec![0x42u8; 32];
        let pk = mldsa44_public_key_from_seed(seed.clone()).unwrap();
        assert_eq!(pk.len(), 1312);

        let msg = b"composite-message-representative".to_vec();
        let ctx = b"COMPSIG-MLDSA44-Ed25519-SHA512".to_vec();
        let sig = mldsa44_sign(seed, msg.clone(), ctx.clone()).unwrap();
        assert_eq!(sig.len(), 2420);

        assert!(mldsa44_verify(pk.clone(), msg.clone(), ctx.clone(), sig.clone()));
        // Wrong context must fail.
        assert!(!mldsa44_verify(pk.clone(), msg.clone(), vec![], sig.clone()));
        // Tampered signature must fail.
        let mut bad_sig = sig.clone();
        bad_sig[0] ^= 1;
        assert!(!mldsa44_verify(pk.clone(), msg.clone(), ctx.clone(), bad_sig));
        // Wrong message must fail.
        let mut other = msg;
        other[0] ^= 1;
        assert!(!mldsa44_verify(pk.clone(), other, ctx, sig));
        // Malformed inputs answer false.
        assert!(!mldsa44_verify(vec![0; 10], vec![], vec![], vec![0; 2420]));
        assert!(!mldsa44_verify(pk, vec![], vec![0; 256], vec![0; 2420]));
    }
}

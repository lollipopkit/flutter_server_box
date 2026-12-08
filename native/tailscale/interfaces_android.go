// Copyright (c) ServerBox Contributors
// SPDX-License-Identifier: AGPL-3.0-or-later

package main

/*
#include <ifaddrs.h>
#include <net/if.h>
#include <netinet/in.h>
#include <string.h>
#include <sys/ioctl.h>
#include <sys/socket.h>
#include <unistd.h>

static int sbm_if_mtu(const char *name) {
	if (name == NULL || name[0] == '\0') {
		return 0;
	}
	int fd = socket(AF_INET, SOCK_DGRAM, 0);
	if (fd < 0) {
		return 0;
	}
	struct ifreq ifr;
	memset(&ifr, 0, sizeof(ifr));
	strncpy(ifr.ifr_name, name, IFNAMSIZ - 1);
	int mtu = 0;
	if (ioctl(fd, SIOCGIFMTU, &ifr) == 0 && ifr.ifr_mtu > 0) {
		mtu = ifr.ifr_mtu;
	}
	close(fd);
	return mtu;
}
*/
import "C"

import (
	"fmt"
	"net"
	"unsafe"

	"tailscale.com/net/netmon"
)

func init() {
	// Go's net.Interfaces uses a netlink request denied to Android apps.
	// Bionic's getifaddrs supports interface discovery with app permissions.
	netmon.RegisterInterfaceGetter(androidInterfaces)
}

func androidInterfaces() ([]netmon.Interface, error) {
	var head *C.struct_ifaddrs
	if result, err := C.getifaddrs(&head); result != 0 {
		return nil, fmt.Errorf("getifaddrs: %w", err)
	}
	defer C.freeifaddrs(head)

	var interfaces []netmon.Interface
	byName := make(map[string]int)
	for item := head; item != nil; item = item.ifa_next {
		if item.ifa_name == nil {
			continue
		}
		ip := androidSockaddrIP(item.ifa_addr)
		if ip == nil {
			continue
		}
		mask := androidSockaddrIP(item.ifa_netmask)
		var ipMask net.IPMask
		if len(mask) == len(ip) {
			ipMask = net.IPMask(mask)
		} else if item.ifa_flags&C.IFF_POINTOPOINT != 0 {
			bits := len(ip) * 8
			ipMask = net.CIDRMask(bits, bits)
		} else {
			continue
		}

		name := C.GoString(item.ifa_name)
		if name == "" {
			continue
		}
		index, found := byName[name]
		if !found {
			mtu := int(C.sbm_if_mtu(item.ifa_name))
			if mtu <= 0 {
				mtu = 1280
			}
			index = len(interfaces)
			byName[name] = index
			interfaces = append(interfaces, netmon.Interface{
				Interface: &net.Interface{
					Index: int(C.if_nametoindex(item.ifa_name)),
					MTU:   mtu,
					Name:  name,
					Flags: androidInterfaceFlags(item.ifa_flags),
				},
			})
		}
		iface := &interfaces[index]
		iface.AltAddrs = append(iface.AltAddrs, &net.IPNet{IP: ip, Mask: ipMask})
	}
	return interfaces, nil
}

func androidSockaddrIP(addr *C.struct_sockaddr) net.IP {
	if addr == nil {
		return nil
	}
	switch addr.sa_family {
	case C.AF_INET:
		ip := &(*C.struct_sockaddr_in)(unsafe.Pointer(addr)).sin_addr
		return C.GoBytes(unsafe.Pointer(ip), net.IPv4len)
	case C.AF_INET6:
		ip := &(*C.struct_sockaddr_in6)(unsafe.Pointer(addr)).sin6_addr
		return C.GoBytes(unsafe.Pointer(ip), net.IPv6len)
	default:
		return nil
	}
}

func androidInterfaceFlags(nativeFlags C.uint) (flags net.Flags) {
	for _, flag := range [...]struct {
		native C.uint
		goFlag net.Flags
	}{
		{C.IFF_UP, net.FlagUp},
		{C.IFF_BROADCAST, net.FlagBroadcast},
		{C.IFF_LOOPBACK, net.FlagLoopback},
		{C.IFF_POINTOPOINT, net.FlagPointToPoint},
		{C.IFF_MULTICAST, net.FlagMulticast},
		{C.IFF_RUNNING, net.FlagRunning},
	} {
		if nativeFlags&flag.native != 0 {
			flags |= flag.goFlag
		}
	}
	return flags
}

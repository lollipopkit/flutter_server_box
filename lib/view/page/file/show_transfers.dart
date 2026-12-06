import 'package:fl_lib/fl_lib.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/view/page/file/file_pane.dart';
import 'package:server_box/view/page/file/transfer_list.dart';

/// Shows the transfers wherever there is room for them.
///
/// In the file tab's second column, where the rail stays visible beside them —
/// a route drawn over everything covers the way back as well as the list. As a
/// page anywhere else: a narrow window, or a browser opened as its own page,
/// has no column to lend.
///
/// One function because there are three toolbars — this device, a server over
/// SFTP, a server over its agent — and the button means the same thing in all
/// of them.
/// Key identifying the global transfer-queue [BarAction] so multi-pane
/// workspaces can deduplicate it into a single workspace-level button while
/// standalone and narrow browsers keep it in their own bar.
const kFileTransfersActionKey = ValueKey('file-transfers-action');

/// Standard toolbar action that opens the transfer queue.
BarAction transfersBarAction(BuildContext context) => BarAction(
  key: kFileTransfersActionKey,
  icon: Icons.downloading,
  label: libL10n.mission,
  onTap: () => showTransfers(context),
);

/// Builds the in-pane transfer list view with a continuous top hairline.
Widget buildTransfersPaneView(BuildContext context, VoidCallback onClose) {
  return Scaffold(
    appBar: CustomAppBar(
      title: Text(
        libL10n.mission,
        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
      ),
      leading: IconButton(
        icon: const Icon(Icons.arrow_back),
        tooltip: libL10n.close,
        onPressed: onClose,
      ),
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(Hairline.thickness),
        child: Divider(
          height: Hairline.thickness,
          thickness: Hairline.thickness,
          color: Hairline.color(context),
        ),
      ),
    ),
    body: const TransferListView(),
  );
}

void showTransfers(BuildContext context) {
  final pane = FilePaneHost.of(context);
  if (pane == null) {
    TransferListPage.route.go(context);
    return;
  }
  pane.open(
    (ctx) => buildTransfersPaneView(ctx, () => FilePaneHost.of(ctx)?.close()),
  );
}

import 'package:flutter/material.dart';

import '../../constants/inventory_theme.dart';

enum InvoiceScanAction { camera, gallery, manual }

enum InvoiceScanFailureAction { retry, chooseAnother, manual, close }

Future<InvoiceScanAction?> showInvoiceScanSheet(BuildContext context) {
  return showModalBottomSheet<InvoiceScanAction>(
    context: context,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (context) {
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 12, 8, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 4, 16, 8),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Scan Supplier Invoice',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: inventoryInk,
                    ),
                  ),
                ),
              ),
              ListTile(
                leading: const Icon(Icons.photo_camera_outlined, color: inventoryGreen),
                title: const Text('Take photo'),
                subtitle: const Text('Capture the invoice with the camera'),
                onTap: () => Navigator.pop(context, InvoiceScanAction.camera),
              ),
              ListTile(
                leading: const Icon(Icons.photo_library_outlined, color: inventoryGreen),
                title: const Text('Choose image'),
                subtitle: const Text('Select a photo or invoice file'),
                onTap: () => Navigator.pop(context, InvoiceScanAction.gallery),
              ),
              ListTile(
                leading: const Icon(Icons.edit_note_outlined, color: inventoryGreen),
                title: const Text('Enter manually'),
                subtitle: const Text('Type the invoice details yourself'),
                onTap: () => Navigator.pop(context, InvoiceScanAction.manual),
              ),
            ],
          ),
        ),
      );
    },
  );
}

Future<InvoiceScanFailureAction?> showInvoiceScanFailureDialog({
  required BuildContext context,
  required String message,
  required bool canRetry,
}) {
  return showDialog<InvoiceScanFailureAction>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Invoice scan failed'),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, InvoiceScanFailureAction.close),
          child: const Text('Close'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, InvoiceScanFailureAction.manual),
          child: const Text('Enter manually'),
        ),
        if (canRetry)
          TextButton(
            onPressed: () => Navigator.pop(context, InvoiceScanFailureAction.retry),
            child: const Text('Retry'),
          ),
        FilledButton(
          onPressed: () =>
              Navigator.pop(context, InvoiceScanFailureAction.chooseAnother),
          style: FilledButton.styleFrom(backgroundColor: inventoryGreen),
          child: const Text('Choose another'),
        ),
      ],
    ),
  );
}

class InvoiceScanOverlay extends StatelessWidget {
  const InvoiceScanOverlay({super.key, required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        const ModalBarrier(dismissible: false, color: Color(0x66000000)),
        Center(
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 32),
            padding: const EdgeInsets.fromLTRB(24, 22, 24, 22),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const CircularProgressIndicator(color: inventoryGreen),
                const SizedBox(height: 16),
                Text(
                  status,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    color: inventoryInk,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Extracting supplier, items, and prices.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: inventoryMuted, height: 1.3),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

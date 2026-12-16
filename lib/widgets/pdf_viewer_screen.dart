/// In-app PDF viewer (flutter_pdfview) used for prediction + lesion reports.
/// Always opened via `context.openPdf` (a `push`), so the back arrow returns
/// to the screen that downloaded the report (result page / tracker detail).
library;

import 'package:flutter/material.dart';
import 'package:flutter_pdfview/flutter_pdfview.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/app_typography.dart';
import 'app_chrome.dart';

class PdfViewerScreen extends StatefulWidget {
  const PdfViewerScreen({
    super.key,
    required this.title,
    required this.filePath,
  });

  final String title;
  final String filePath;

  @override
  State<PdfViewerScreen> createState() => _PdfViewerScreenState();
}

class _PdfViewerScreenState extends State<PdfViewerScreen> {
  bool _loaded = false;
  int _pages = 0;
  int _page = 1;
  String? _error;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: DcColors.bgSoft,
      appBar: AppBar(
        // Explicit back affordance — closes the viewer and returns to the
        // report's source screen (prediction result / lesion tracker).
        leading: const DcBackLeading(),
        title: Text(widget.title, style: DcType.h5(), overflow: TextOverflow.ellipsis),
        actions: [
          if (_pages > 0)
            Center(
              child: Padding(
                padding: const EdgeInsets.only(right: 16),
                child: Text('$_page / $_pages',
                    style: DcType.small(color: DcColors.textMuted)),
              ),
            ),
        ],
      ),
      body: Stack(
        children: [
          PDFView(
            filePath: widget.filePath,
            enableSwipe: true,
            swipeHorizontal: false,
            autoSpacing: true,
            pageFling: false,
            onPageChanged: (page, total) {
              setState(() {
                _page = (page ?? 0) + 1;
                _pages = total ?? _pages;
              });
            },
            onRender: (pages) => setState(() {
              _pages = pages ?? 0;
              _loaded = true;
            }),
            onError: (error) => setState(() {
              _error = error?.toString() ?? 'Could not render the PDF.';
              _loaded = true;
            }),
          ),
          if (!_loaded)
            const Center(child: CircularProgressIndicator()),
          if (_error != null)
            Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  _error!,
                  style: DcType.small(color: DcColors.danger),
                  textAlign: TextAlign.center,
                ),
              ),
            ),
        ],
      ),
    );
  }
}




// ============================================================
// FICHIER : lib/screens/caisse/receipt_screen.dart
// ============================================================

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';

import '../../main.dart';
import '../../models/article.dart';
import '../../services/vente_service.dart';

class ReceiptScreen extends StatefulWidget {
  const ReceiptScreen({
    super.key,
    required this.vente,
    required this.nomBoutique,
  });

  final Vente vente;
  final String nomBoutique;

  @override
  State<ReceiptScreen> createState() => _ReceiptScreenState();
}

class _ReceiptScreenState extends State<ReceiptScreen> {
  bool _isSharing = false;
  bool _isPrinting = false;

  String _formatDate(DateTime dt) {
    final String d = dt.day.toString().padLeft(2, '0');
    final String m = dt.month.toString().padLeft(2, '0');
    final String y = dt.year.toString();
    final String h = dt.hour.toString().padLeft(2, '0');
    final String min = dt.minute.toString().padLeft(2, '0');
    return '$d/$m/$y à $h:$min';
  }

  String get _qrPayload =>
      'BOUTIKPRO|TICKET:${widget.vente.numeroTicket}|BOUTIQUE:${widget.nomBoutique}|'
      'TOTAL:${widget.vente.montantTotal.round()}FCFA|MODE:${widget.vente.modePaiement}';

  Future<Uint8List> _buildPdfBytes() async {
    final Vente v = widget.vente;
    final pw.Document pdf = pw.Document();

    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.roll80,
        margin: const pw.EdgeInsets.all(14),
        build: (pw.Context context) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            children: <pw.Widget>[
              pw.Center(
                child: pw.Text(
                  widget.nomBoutique,
                  style: pw.TextStyle(
                    fontSize: 15,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
              ),
              pw.SizedBox(height: 4),
              pw.Center(
                child: pw.Text(
                  'REÇU N° #${v.numeroTicket}',
                  style: pw.TextStyle(
                    fontSize: 11,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
              ),
              pw.SizedBox(height: 6),
              pw.Divider(thickness: 0.7),
              pw.SizedBox(height: 4),
              _pdfMetaRow('Date', _formatDate(v.createdAt)),
              _pdfMetaRow(
                'Client',
                (v.clientNom != null && v.clientNom!.isNotEmpty)
                    ? v.clientNom!
                    : 'Client comptant',
              ),
              _pdfMetaRow(
                'Vendeur',
                v.vendeurNom.isNotEmpty ? v.vendeurNom : '-',
              ),
              _pdfMetaRow('Paiement', v.modePaiement),
              pw.SizedBox(height: 6),
              pw.Divider(thickness: 0.7),
              pw.SizedBox(height: 6),
              for (final LigneVente item in v.articles) ...<pw.Widget>[
                pw.Row(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: <pw.Widget>[
                    pw.Expanded(
                      child: pw.Text(
                        '${item.nom} (x${item.quantite})',
                        style: const pw.TextStyle(fontSize: 9.5),
                      ),
                    ),
                    pw.SizedBox(width: 8),
                    pw.Text(
                      formatFcfa(item.sousTotal),
                      style: pw.TextStyle(
                        fontSize: 9.5,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                pw.SizedBox(height: 4),
              ],
              pw.SizedBox(height: 4),
              pw.Divider(thickness: 0.9),
              pw.SizedBox(height: 6),
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: <pw.Widget>[
                  pw.Text(
                    'TOTAL PAYÉ',
                    style: pw.TextStyle(
                      fontSize: 11,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                  pw.Text(
                    formatFcfa(v.montantTotal),
                    style: pw.TextStyle(
                      fontSize: 12,
                      fontWeight: pw.FontWeight.bold,
                      color: PdfColor.fromHex('#059669'),
                    ),
                  ),
                ],
              ),
              pw.SizedBox(height: 12),
              pw.Center(
                child: pw.BarcodeWidget(
                  barcode: pw.Barcode.qrCode(),
                  data: _qrPayload,
                  width: 72,
                  height: 72,
                ),
              ),
              pw.SizedBox(height: 8),
              pw.Center(
                child: pw.Text(
                  'Merci pour votre achat !',
                  style: const pw.TextStyle(fontSize: 9),
                ),
              ),
            ],
          );
        },
      ),
    );

    return pdf.save();
  }

  pw.Widget _pdfMetaRow(String label, String value) {
    return pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 2),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: <pw.Widget>[
          pw.Text(label, style: const pw.TextStyle(fontSize: 8.5)),
          pw.Text(
            value,
            style: pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold),
          ),
        ],
      ),
    );
  }

  Future<void> _shareOnWhatsApp() async {
    setState(() => _isSharing = true);
    try {
      final Uint8List pdfBytes = await _buildPdfBytes();
      final Directory tempDir = await getTemporaryDirectory();
      final File file = File(
        '${tempDir.path}/recu_boutikpro_${widget.vente.numeroTicket}.pdf',
      );
      await file.writeAsBytes(pdfBytes, flush: true);

      await Share.shareXFiles(
        <XFile>[XFile(file.path, mimeType: 'application/pdf')],
        text:
            'Reçu n° #${widget.vente.numeroTicket} • ${widget.nomBoutique} — '
            'Total : ${formatFcfa(widget.vente.montantTotal)}',
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Impossible de générer ou partager le reçu PDF.'),
          backgroundColor: BoutikColors.alert,
        ),
      );
    } finally {
      if (mounted) setState(() => _isSharing = false);
    }
  }

  Future<void> _printPdf() async {
    setState(() => _isPrinting = true);
    try {
      final Uint8List pdfBytes = await _buildPdfBytes();
      await Printing.layoutPdf(
        name: 'recu_boutikpro_${widget.vente.numeroTicket}.pdf',
        onLayout: (_) async => pdfBytes,
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Impossible d\'ouvrir l\'impression PDF.'),
          backgroundColor: BoutikColors.alert,
        ),
      );
    } finally {
      if (mounted) setState(() => _isPrinting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final Vente v = widget.vente;
    final String clientLabel =
        (v.clientNom != null && v.clientNom!.trim().isNotEmpty)
            ? v.clientNom!.trim()
            : 'Client comptant';

    return Scaffold(
      backgroundColor: BoutikColors.background,
      appBar: AppBar(
        backgroundColor: BoutikColors.primary,
        foregroundColor: Colors.white,
        title: const Text(
          'Reçu de vente',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: SafeArea(
        child: Column(
          children: <Widget>[
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 18, 16, 20),
                child: Column(
                  children: <Widget>[
                    // Confirmation discrète
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: <Widget>[
                        const Icon(
                          Icons.check_circle_rounded,
                          color: BoutikColors.action,
                          size: 20,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'Vente enregistrée avec succès',
                          style: textTheme.titleSmall?.copyWith(
                            color: BoutikColors.action,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // Carte blanche style ticket de caisse moderne
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: BoutikColors.surface,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: BoutikColors.border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          Text(
                            'REÇU N° #${v.numeroTicket} • ${widget.nomBoutique}',
                            textAlign: TextAlign.center,
                            style: textTheme.titleSmall?.copyWith(
                              color: BoutikColors.primary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            _formatDate(v.createdAt),
                            textAlign: TextAlign.center,
                            style: textTheme.bodySmall?.copyWith(
                              color: BoutikColors.textMuted,
                            ),
                          ),
                          const SizedBox(height: 16),
                          const _DashedDivider(),
                          const SizedBox(height: 14),

                          _ReceiptMetaRow(label: 'Client', value: clientLabel),
                          if (v.vendeurNom.isNotEmpty) ...<Widget>[
                            const SizedBox(height: 6),
                            _ReceiptMetaRow(
                              label: 'Vendeur',
                              value: v.vendeurNom,
                            ),
                          ],
                          const SizedBox(height: 6),
                          _ReceiptMetaRow(
                            label: 'Mode de paiement',
                            value: v.modePaiement,
                          ),

                          const SizedBox(height: 14),
                          const _DashedDivider(),
                          const SizedBox(height: 14),

                          // En-tête colonnes
                          Row(
                            children: <Widget>[
                              Expanded(
                                child: Text(
                                  'Article',
                                  style: textTheme.labelSmall?.copyWith(
                                    color: BoutikColors.textMuted,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              Text(
                                'Sous-total',
                                style: textTheme.labelSmall?.copyWith(
                                  color: BoutikColors.textMuted,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),

                          for (final LigneVente item
                              in v.articles) ...<Widget>[
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: <Widget>[
                                      Text(
                                        item.nom,
                                        style: textTheme.bodyMedium?.copyWith(
                                          color: BoutikColors.primary,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      Text(
                                        '${item.quantite} × ${formatFcfa(item.prixVente)}',
                                        style: textTheme.bodySmall?.copyWith(
                                          color: BoutikColors.textMuted,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Text(
                                  formatFcfa(item.sousTotal),
                                  style: textTheme.bodyMedium?.copyWith(
                                    color: BoutikColors.primary,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                          ],

                          const SizedBox(height: 4),
                          const _DashedDivider(),
                          const SizedBox(height: 14),

                          // Total payé vert gras + mode de paiement
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: <Widget>[
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    'Total payé',
                                    style: textTheme.titleSmall?.copyWith(
                                      color: BoutikColors.primary,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  Text(
                                    v.modePaiement,
                                    style: textTheme.bodySmall?.copyWith(
                                      color: BoutikColors.textMuted,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                              Text(
                                formatFcfa(v.montantTotal),
                                style: textTheme.headlineSmall?.copyWith(
                                  color: BoutikColors.action,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),

                          const SizedBox(height: 20),

                          // QR Code en bas du ticket
                          Center(
                            child: Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: BoutikColors.background,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: BoutikColors.border),
                              ),
                              child: QrImageView(
                                data: _qrPayload,
                                version: QrVersions.auto,
                                size: 128,
                                backgroundColor: Colors.white,
                                eyeStyle: const QrEyeStyle(
                                  eyeShape: QrEyeShape.square,
                                  color: BoutikColors.primary,
                                ),
                                dataModuleStyle: const QrDataModuleStyle(
                                  dataModuleShape: QrDataModuleShape.square,
                                  color: BoutikColors.primary,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            'Merci pour votre confiance !',
                            textAlign: TextAlign.center,
                            style: textTheme.bodySmall?.copyWith(
                              color: BoutikColors.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Deux boutons d'action en bas
            Container(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              decoration: const BoxDecoration(
                color: BoutikColors.surface,
                border: Border(
                  top: BorderSide(color: BoutikColors.border, width: 1),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  ElevatedButton.icon(
                    onPressed: _isSharing ? null : _shareOnWhatsApp,
                    icon: _isSharing
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.share_rounded, size: 18),
                    label: Text(
                      _isSharing
                          ? 'Génération du PDF...'
                          : 'Envoyer sur WhatsApp',
                    ),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: _isPrinting ? null : _printPdf,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: BoutikColors.primary,
                      side: const BorderSide(color: BoutikColors.border),
                      minimumSize: const Size(double.infinity, 50),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      textStyle: textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    icon: _isPrinting
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: BoutikColors.primary,
                            ),
                          )
                        : const Icon(Icons.print_outlined, size: 18),
                    label: Text(
                      _isPrinting ? 'Préparation...' : 'Imprimer / PDF',
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ReceiptMetaRow extends StatelessWidget {
  const _ReceiptMetaRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: <Widget>[
        Text(
          label,
          style: textTheme.bodySmall?.copyWith(color: BoutikColors.textMuted),
        ),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.right,
            overflow: TextOverflow.ellipsis,
            style: textTheme.bodySmall?.copyWith(
              color: BoutikColors.primary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}

class _DashedDivider extends StatelessWidget {
  const _DashedDivider();

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final int dashCount = (constraints.constrainWidth() / 10).floor();
        return Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: List<Widget>.generate(
            dashCount,
            (_) => const SizedBox(
              width: 5,
              height: 1,
              child: DecoratedBox(
                decoration: BoxDecoration(color: BoutikColors.border),
              ),
            ),
          ),
        );
      },
    );
  }
}
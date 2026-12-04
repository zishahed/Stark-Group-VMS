import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:desktop_drop/desktop_drop.dart';
import 'package:file_picker/file_picker.dart';
import 'package:file_saver/file_saver.dart';
import 'package:material_ui/material_ui.dart';

import 'api.dart';

const _documentsGreen = Color(0xFF276447);
const _documentsMuted = Color(0xFF647368);
const _documentsBorder = Color(0xFFE4E9E2);
const _documentUploadLimit = 15 * 1024 * 1024;

class VehicleDocumentsPanel extends StatefulWidget {
  final ApiClient api;
  final Vehicle vehicle;

  const VehicleDocumentsPanel({
    super.key,
    required this.api,
    required this.vehicle,
  });

  @override
  State<VehicleDocumentsPanel> createState() => _VehicleDocumentsPanelState();
}

class _VehicleDocumentsPanelState extends State<VehicleDocumentsPanel> {
  List<VehicleDocument> _documents = const [];
  bool _loading = true;
  bool _uploading = false;
  String? _error;
  String? _downloadingId;

  @override
  void initState() {
    super.initState();
    _loadDocuments();
  }

  @override
  void didUpdateWidget(covariant VehicleDocumentsPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.vehicle.id != widget.vehicle.id) {
      _loadDocuments();
    }
  }

  Future<void> _loadDocuments() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final documents = await widget.api.listVehicleDocuments(
        widget.vehicle.id,
      );
      if (!mounted) return;
      setState(() {
        _documents = documents;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Unable to load documents: $error';
      });
    }
  }

  Future<void> _upload() async {
    final draft = await showVehicleDocumentUploadDialog(context);
    if (draft == null || !mounted) return;

    setState(() {
      _uploading = true;
      _error = null;
    });
    try {
      await widget.api.uploadVehicleDocument(
        vehicleId: widget.vehicle.id,
        documentType: draft.documentType,
        bytes: draft.bytes,
        filename: draft.filename,
        documentName: draft.documentName,
        documentNumber: draft.documentNumber,
        issueDate: draft.issueDate,
        expiryDate: draft.expiryDate,
      );
      await _loadDocuments();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _uploading = false;
        _error = 'Unable to upload document: $error';
      });
      return;
    }
    if (!mounted) return;
    setState(() => _uploading = false);
  }

  Future<void> _download(VehicleDocument document) async {
    setState(() {
      _downloadingId = document.id;
      _error = null;
    });
    try {
      final bytes = await widget.api.downloadVehicleDocument(document.id);
      final extension = _extension(document.originalFilename);
      final filename = extension.isEmpty
          ? document.originalFilename
          : document.originalFilename.substring(
              0,
              document.originalFilename.length - extension.length - 1,
            );
      await FileSaver.instance.saveFile(
        name: filename,
        bytes: bytes,
        fileExtension: extension,
        mimeType: MimeType.custom,
        customMimeType: document.contentType,
      );
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = 'Unable to download document: $error');
    } finally {
      if (mounted) setState(() => _downloadingId = null);
    }
  }

  Future<void> _edit(VehicleDocument document) async {
    final changes = await showDialog<_DocumentMetadata>(
      context: context,
      builder: (context) => _DocumentMetadataDialog(document: document),
    );
    if (changes == null || !mounted) return;
    setState(() => _error = null);
    try {
      await widget.api.updateVehicleDocument(
        documentId: document.id,
        documentType: changes.documentType,
        documentName: changes.documentName,
        documentNumber: changes.documentNumber,
        issueDate: changes.issueDate,
        expiryDate: changes.expiryDate,
      );
      await _loadDocuments();
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = 'Unable to update document: $error');
    }
  }

  Future<void> _delete(VehicleDocument document) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete this document?'),
        content: Text(
          '${document.documentName} will be removed from this vehicle.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _error = null);
    try {
      await widget.api.deleteVehicleDocument(document.id);
      await _loadDocuments();
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = 'Unable to delete document: $error');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFFAFBF9),
        border: Border.all(color: _documentsBorder),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Vehicle documents',
                  style: TextStyle(
                    color: _documentsGreen,
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: _uploading ? null : _upload,
                icon: _uploading
                    ? const SizedBox(
                        width: 15,
                        height: 15,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.add, size: 18),
                label: Text(_uploading ? 'Uploading' : 'Upload'),
              ),
            ],
          ),
          const SizedBox(height: 4),
          const Text(
            'PDF or image · up to 15 MB. Same type and name archives the old version.',
            style: TextStyle(color: _documentsMuted, fontSize: 11),
          ),
          if (_error != null) ...[
            const SizedBox(height: 10),
            Text(
              _error!,
              style: const TextStyle(color: Color(0xFFB3261E), fontSize: 12),
            ),
          ],
          if (_loading) ...[
            const SizedBox(height: 14),
            const Center(
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
          ] else if (_documents.isEmpty) ...[
            const SizedBox(height: 14),
            const Text(
              'No documents uploaded yet.',
              style: TextStyle(color: _documentsMuted, fontSize: 12),
            ),
          ] else ...[
            const SizedBox(height: 10),
            for (var index = 0; index < _documents.length; index++) ...[
              if (index > 0) const Divider(height: 14),
              _DocumentListTile(
                document: _documents[index],
                downloading: _downloadingId == _documents[index].id,
                onDownload: () => _download(_documents[index]),
                onEdit: () => _edit(_documents[index]),
                onDelete: () => _delete(_documents[index]),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _DocumentListTile extends StatelessWidget {
  final VehicleDocument document;
  final bool downloading;
  final VoidCallback onDownload;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _DocumentListTile({
    required this.document,
    required this.downloading,
    required this.onDownload,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final status = _documentStatus(document);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Container(
          width: 34,
          height: 38,
          decoration: BoxDecoration(
            color: const Color(0xFFE8ECE8),
            borderRadius: BorderRadius.circular(9),
          ),
          child: const Icon(
            Icons.description_outlined,
            color: _documentsGreen,
            size: 19,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                document.documentName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: _documentsGreen,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                document.originalFilename,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: _documentsMuted, fontSize: 11),
              ),
            ],
          ),
        ),
        const SizedBox(width: 7),
        Text(
          status.label,
          style: TextStyle(
            color: status.color,
            fontSize: 10,
            fontWeight: FontWeight.w700,
          ),
        ),
        IconButton(
          tooltip: 'Download ${document.documentName}',
          onPressed: downloading ? null : onDownload,
          visualDensity: VisualDensity.compact,
          icon: downloading
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.download_outlined, size: 18),
        ),
        PopupMenuButton<String>(
          tooltip: 'Document actions',
          onSelected: (action) {
            if (action == 'edit') onEdit();
            if (action == 'delete') onDelete();
          },
          itemBuilder: (context) => const [
            PopupMenuItem(value: 'edit', child: Text('Edit details')),
            PopupMenuItem(value: 'delete', child: Text('Delete')),
          ],
        ),
      ],
    );
  }
}

class _DocumentStatus {
  final String label;
  final Color color;

  const _DocumentStatus(this.label, this.color);
}

_DocumentStatus _documentStatus(VehicleDocument document) {
  if (!document.current) {
    return const _DocumentStatus('Archived', _documentsMuted);
  }
  final expiryDate = document.expiryDate;
  if (expiryDate == null) {
    return const _DocumentStatus('On file', _documentsMuted);
  }
  final today = DateTime.now();
  final todayDate = DateTime(today.year, today.month, today.day);
  final expiry = DateTime(expiryDate.year, expiryDate.month, expiryDate.day);
  if (expiry.isBefore(todayDate)) {
    return const _DocumentStatus('Expired', Color(0xFFC62828));
  }
  if (!expiry.isAfter(todayDate.add(const Duration(days: 30)))) {
    return const _DocumentStatus('Expiring soon', Color(0xFFB56B00));
  }
  return const _DocumentStatus('Valid', Color(0xFF16834A));
}

class VehicleDocumentDraft {
  final VehicleDocumentType documentType;
  final Uint8List bytes;
  final String filename;
  final String documentName;
  final String? documentNumber;
  final DateTime issueDate;
  final DateTime? expiryDate;

  const VehicleDocumentDraft({
    required this.documentType,
    required this.bytes,
    required this.filename,
    required this.documentName,
    required this.documentNumber,
    required this.issueDate,
    required this.expiryDate,
  });
}

Future<VehicleDocumentDraft?> showVehicleDocumentUploadDialog(
  BuildContext context,
) {
  return showDialog<VehicleDocumentDraft>(
    context: context,
    barrierDismissible: false,
    builder: (context) => const _VehicleDocumentDialog(),
  );
}

class _VehicleDocumentDialog extends StatefulWidget {
  const _VehicleDocumentDialog();

  @override
  State<_VehicleDocumentDialog> createState() => _VehicleDocumentDialogState();
}

class _VehicleDocumentDialogState extends State<_VehicleDocumentDialog> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _numberController = TextEditingController();
  VehicleDocumentType _type = VehicleDocumentType.registration;
  Uint8List? _bytes;
  String? _filename;
  DateTime? _issueDate;
  DateTime? _expiryDate;
  String? _error;
  bool _picking = false;
  bool _dragging = false;
  bool _confirmingClose = false;
  bool _allowPop = false;

  bool get _hasProgress =>
      _bytes != null ||
      _issueDate != null ||
      _expiryDate != null ||
      _numberController.text.trim().isNotEmpty ||
      _type != VehicleDocumentType.registration ||
      (_type == VehicleDocumentType.other &&
          _nameController.text.trim().isNotEmpty);

  @override
  void initState() {
    super.initState();
    _nameController.text = _type.label;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _numberController.dispose();
    super.dispose();
  }

  Future<void> _attemptClose() async {
    if (_confirmingClose) return;
    if (!_hasProgress) {
      Navigator.pop(context);
      return;
    }
    _confirmingClose = true;
    final discard = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Discard this document?'),
        content: const Text(
          'The selected file and details have not been uploaded.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Discard'),
          ),
        ],
      ),
    );
    _confirmingClose = false;
    if (discard == true && mounted) {
      _allowPop = true;
      setState(() {});
      await WidgetsBinding.instance.endOfFrame;
      if (mounted) Navigator.pop(context);
    }
  }

  Future<void> _acceptFile(String filename, Uint8List bytes) async {
    if (!_allowedDocumentFilename(filename)) {
      throw const FormatException(
        'Choose a PDF, JPEG, PNG, GIF, or WebP file.',
      );
    }
    if (bytes.length > _documentUploadLimit) {
      throw const FormatException('The maximum file size is 15 MB.');
    }
    if (!mounted) return;
    setState(() {
      _bytes = bytes;
      _filename = filename;
      _picking = false;
      _error = null;
    });
  }

  Future<void> _pickFile() async {
    setState(() {
      _picking = true;
      _error = null;
    });
    try {
      final file = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: const ['pdf', 'jpg', 'jpeg', 'png', 'gif', 'webp'],
      );
      if (file == null) {
        if (mounted) setState(() => _picking = false);
        return;
      }
      if (!_allowedDocumentFilename(file.name)) {
        throw const FormatException(
          'Choose a PDF, JPEG, PNG, GIF, or WebP file.',
        );
      }
      final fileSize = await file.length();
      if (fileSize == null) {
        throw const FormatException(
          'Could not determine the selected file size.',
        );
      }
      if (fileSize > _documentUploadLimit) {
        throw const FormatException('The maximum file size is 15 MB.');
      }
      final bytes = await file.readAsBytes();
      await _acceptFile(file.name, bytes);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _picking = false;
        _error = 'Could not select this file: $error';
      });
    }
  }

  Future<void> _handleDrop(DropDoneDetails details) async {
    if (details.files.length > 1) {
      if (mounted) {
        setState(() {
          _dragging = false;
          _error = 'Drop one document at a time.';
        });
      }
      return;
    }
    final file = details.files.isEmpty ? null : details.files.first;
    if (file == null) return;
    setState(() {
      _picking = true;
      _dragging = false;
      _error = null;
    });
    try {
      if (!_allowedDocumentFilename(file.name)) {
        throw const FormatException(
          'Choose a PDF, JPEG, PNG, GIF, or WebP file.',
        );
      }
      final fileSize = await file.length();
      if (fileSize > _documentUploadLimit) {
        throw const FormatException('The maximum file size is 15 MB.');
      }
      await _acceptFile(file.name, await file.readAsBytes());
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _picking = false;
        _error = 'Could not use the dropped file: $error';
      });
    }
  }

  Widget _documentNameField() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        border: _type == VehicleDocumentType.other
            ? null
            : Border.all(color: _documentsBorder),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Document name',
            style: TextStyle(color: _documentsMuted, fontSize: 12),
          ),
          DropdownButtonHideUnderline(
            child: DropdownButton<VehicleDocumentType>(
              value: _type,
              isExpanded: true,
              items: VehicleDocumentType.values
                  .map(
                    (type) =>
                        DropdownMenuItem(value: type, child: Text(type.label)),
                  )
                  .toList(),
              onChanged: (type) {
                if (type == null) return;
                setState(() {
                  _type = type;
                  _nameController.text = type == VehicleDocumentType.other
                      ? ''
                      : type.label;
                });
              },
            ),
          ),
          if (_type == VehicleDocumentType.other) ...[
            TextFormField(
              controller: _nameController,
              maxLength: 150,
              decoration: const InputDecoration(
                hintText: 'Enter a name for this document',
                counterText: '',
                isDense: true,
                filled: true,
                fillColor: Colors.transparent,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                disabledBorder: InputBorder.none,
                errorBorder: InputBorder.none,
                focusedErrorBorder: InputBorder.none,
                contentPadding: EdgeInsets.symmetric(vertical: 8),
              ),
              validator: (value) =>
                  _type == VehicleDocumentType.other &&
                      (value == null || value.trim().isEmpty)
                  ? 'Enter a custom document name'
                  : null,
            ),
          ],
        ],
      ),
    );
  }

  Widget _datesSection() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF0F6F1),
        border: Border.all(color: const Color(0xFFD8E5DB)),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.event_note_outlined, size: 18, color: _documentsGreen),
              SizedBox(width: 8),
              Text(
                'Document dates',
                style: TextStyle(
                  color: _documentsGreen,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _DocumentDateCard(
                  label: 'Issue date *',
                  date: _issueDate,
                  onTap: () async {
                    final date = await _chooseDate(_issueDate);
                    if (date != null) setState(() => _issueDate = date);
                  },
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _DocumentDateCard(
                  label: 'Expiry date',
                  date: _expiryDate,
                  optional: true,
                  onTap: () async {
                    final date = await _chooseDate(
                      _expiryDate,
                      firstDate: _issueDate ?? DateTime(1950),
                    );
                    if (date != null) setState(() => _expiryDate = date);
                  },
                  onClear: _expiryDate == null
                      ? null
                      : () => setState(() => _expiryDate = null),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _fileDropZone() {
    return DropTarget(
      onDragEntered: (_) => setState(() => _dragging = true),
      onDragExited: (_) => setState(() => _dragging = false),
      onDragDone: (details) => unawaited(_handleDrop(details)),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: _picking ? null : _pickFile,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            width: double.infinity,
            constraints: const BoxConstraints(minHeight: 150),
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 24),
            decoration: BoxDecoration(
              color: _dragging
                  ? const Color(0xFFE7F2E9)
                  : const Color(0xFFF8FAF8),
              border: Border.all(
                color: _dragging ? _documentsGreen : _documentsBorder,
                width: _dragging ? 2 : 1,
              ),
              borderRadius: BorderRadius.circular(14),
            ),
            child: _picking
                ? const Center(child: CircularProgressIndicator(strokeWidth: 2))
                : _filename == null
                ? const Column(
                    children: [
                      Icon(
                        Icons.cloud_upload_outlined,
                        color: _documentsGreen,
                        size: 30,
                      ),
                      SizedBox(height: 7),
                      Text(
                        'Drop a file here or browse',
                        style: TextStyle(
                          color: _documentsGreen,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      SizedBox(height: 3),
                      Text(
                        'PDF, JPG, PNG, GIF, or WebP · up to 15 MB',
                        style: TextStyle(color: _documentsMuted, fontSize: 11),
                      ),
                    ],
                  )
                : Row(
                    children: [
                      const Icon(
                        Icons.description_outlined,
                        color: _documentsGreen,
                        size: 26,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          _filename!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: _documentsGreen,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Discard this document',
                        onPressed: _attemptClose,
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }

  Future<DateTime?> _chooseDate(DateTime? current, {DateTime? firstDate}) {
    final now = DateTime.now();
    return showDatePicker(
      context: context,
      initialDate: current ?? now,
      firstDate: firstDate ?? DateTime(1950),
      lastDate: DateTime(2100),
    );
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    if (_bytes == null || _filename == null) {
      setState(() => _error = 'Choose a PDF or image file.');
      return;
    }
    if (_issueDate == null) {
      setState(() => _error = 'Choose the issue date.');
      return;
    }
    if (_expiryDate != null && _expiryDate!.isBefore(_issueDate!)) {
      setState(() => _error = 'Expiry date cannot be before issue date.');
      return;
    }
    Navigator.pop(
      context,
      VehicleDocumentDraft(
        documentType: _type,
        bytes: _bytes!,
        filename: _filename!,
        documentName: _type == VehicleDocumentType.other
            ? _nameController.text.trim()
            : _type.label,
        documentNumber: _numberController.text.trim().isEmpty
            ? null
            : _numberController.text.trim(),
        issueDate: _issueDate!,
        expiryDate: _expiryDate,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context);
    return PopScope<VehicleDocumentDraft>(
      canPop: !_hasProgress || _allowPop,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) unawaited(_attemptClose());
      },
      child: Dialog(
        backgroundColor: const Color(0xFFFAFBF9),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: SizedBox(
          width: math.min(640.0, math.max(0.0, screen.width - 40)),
          height: math.min(650.0, math.max(0.0, screen.height - 60)),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 16, 10, 8),
                child: Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Upload vehicle document',
                        style: TextStyle(
                          fontSize: 21,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Close upload',
                      onPressed: _attemptClose,
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) => Form(
                    key: _formKey,
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(22, 8, 22, 18),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          minHeight: math.max(0, constraints.maxHeight - 26),
                        ),
                        child: IntrinsicHeight(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(child: _fileDropZone()),
                              const SizedBox(height: 14),
                              _documentNameField(),
                              const SizedBox(height: 10),
                              TextFormField(
                                controller: _numberController,
                                maxLength: 100,
                                decoration: const InputDecoration(
                                  labelText: 'Document number (optional)',
                                  counterText: '',
                                ),
                              ),
                              const SizedBox(height: 14),
                              _datesSection(),
                              if (_error != null) ...[
                                const SizedBox(height: 8),
                                Text(
                                  _error!,
                                  style: const TextStyle(
                                    color: Color(0xFFB3261E),
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 8, 22, 18),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: _attemptClose,
                      child: const Text('Cancel'),
                    ),
                    const SizedBox(width: 12),
                    FilledButton(
                      onPressed: _save,
                      child: const Text('Upload document'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

bool _allowedDocumentFilename(String filename) {
  final extension = _extension(filename);
  return const {'pdf', 'jpg', 'jpeg', 'png', 'gif', 'webp'}.contains(extension);
}

class _DocumentDateCard extends StatelessWidget {
  final String label;
  final DateTime? date;
  final bool optional;
  final VoidCallback onTap;
  final VoidCallback? onClear;

  const _DocumentDateCard({
    required this.label,
    required this.date,
    required this.onTap,
    this.optional = false,
    this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(11),
      child: Container(
        constraints: const BoxConstraints(minHeight: 76),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: _documentsBorder),
          borderRadius: BorderRadius.circular(11),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.calendar_month_outlined,
              color: _documentsGreen,
              size: 19,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: _documentsMuted,
                      fontSize: 10,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    date == null
                        ? (optional ? 'Not set' : 'Select date')
                        : _formatDate(date!),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: _documentsGreen,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
            if (onClear != null)
              IconButton(
                tooltip: 'Clear expiry date',
                visualDensity: VisualDensity.compact,
                onPressed: onClear,
                icon: const Icon(Icons.close, size: 16),
              ),
          ],
        ),
      ),
    );
  }
}

class _DocumentMetadata {
  final VehicleDocumentType documentType;
  final String documentName;
  final String? documentNumber;
  final DateTime issueDate;
  final DateTime? expiryDate;

  const _DocumentMetadata({
    required this.documentType,
    required this.documentName,
    required this.documentNumber,
    required this.issueDate,
    required this.expiryDate,
  });
}

class _DocumentMetadataDialog extends StatefulWidget {
  final VehicleDocument document;

  const _DocumentMetadataDialog({required this.document});

  @override
  State<_DocumentMetadataDialog> createState() =>
      _DocumentMetadataDialogState();
}

class _DocumentMetadataDialogState extends State<_DocumentMetadataDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _numberController;
  late VehicleDocumentType _type;
  late DateTime _issueDate;
  DateTime? _expiryDate;
  String? _error;

  @override
  void initState() {
    super.initState();
    final document = widget.document;
    _nameController = TextEditingController(text: document.documentName);
    _numberController = TextEditingController(
      text: document.documentNumber ?? '',
    );
    _type = document.documentType;
    _issueDate = document.issueDate;
    _expiryDate = document.expiryDate;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _numberController.dispose();
    super.dispose();
  }

  Future<DateTime?> _chooseDate(DateTime? current, {DateTime? firstDate}) {
    return showDatePicker(
      context: context,
      initialDate: current ?? DateTime.now(),
      firstDate: firstDate ?? DateTime(1950),
      lastDate: DateTime(2100),
    );
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    if (_expiryDate != null && _expiryDate!.isBefore(_issueDate)) {
      setState(() => _error = 'Expiry date cannot be before issue date.');
      return;
    }
    Navigator.pop(
      context,
      _DocumentMetadata(
        documentType: _type,
        documentName: _type == VehicleDocumentType.other
            ? _nameController.text.trim()
            : _type.label,
        documentNumber: _numberController.text.trim().isEmpty
            ? null
            : _numberController.text.trim(),
        issueDate: _issueDate,
        expiryDate: _expiryDate,
      ),
    );
  }

  Widget _documentNameField() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        border: _type == VehicleDocumentType.other
            ? null
            : Border.all(color: _documentsBorder),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Document name',
            style: TextStyle(color: _documentsMuted, fontSize: 12),
          ),
          DropdownButtonHideUnderline(
            child: DropdownButton<VehicleDocumentType>(
              value: _type,
              isExpanded: true,
              items: VehicleDocumentType.values
                  .map(
                    (type) =>
                        DropdownMenuItem(value: type, child: Text(type.label)),
                  )
                  .toList(),
              onChanged: (type) {
                if (type == null) return;
                setState(() {
                  _type = type;
                  _nameController.text = type == VehicleDocumentType.other
                      ? ''
                      : type.label;
                });
              },
            ),
          ),
          if (_type == VehicleDocumentType.other)
            TextFormField(
              controller: _nameController,
              maxLength: 150,
              decoration: const InputDecoration(
                hintText: 'Enter a name for this document',
                counterText: '',
                isDense: true,
                filled: true,
                fillColor: Colors.transparent,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                disabledBorder: InputBorder.none,
                errorBorder: InputBorder.none,
                focusedErrorBorder: InputBorder.none,
                contentPadding: EdgeInsets.symmetric(vertical: 8),
              ),
              validator: (value) => value == null || value.trim().isEmpty
                  ? 'Enter a custom document name'
                  : null,
            ),
        ],
      ),
    );
  }

  Widget _datesSection() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF0F6F1),
        border: Border.all(color: const Color(0xFFD8E5DB)),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.event_note_outlined, size: 18, color: _documentsGreen),
              SizedBox(width: 8),
              Text(
                'Document dates',
                style: TextStyle(
                  color: _documentsGreen,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _DocumentDateCard(
                  label: 'Issue date *',
                  date: _issueDate,
                  onTap: () async {
                    final date = await _chooseDate(_issueDate);
                    if (date != null) setState(() => _issueDate = date);
                  },
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _DocumentDateCard(
                  label: 'Expiry date',
                  date: _expiryDate,
                  optional: true,
                  onTap: () async {
                    final date = await _chooseDate(
                      _expiryDate,
                      firstDate: _issueDate,
                    );
                    if (date != null) setState(() => _expiryDate = date);
                  },
                  onClear: _expiryDate == null
                      ? null
                      : () => setState(() => _expiryDate = null),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context);
    return Dialog(
      backgroundColor: const Color(0xFFFAFBF9),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: math.min(640.0, math.max(0.0, screen.width - 40)),
          maxHeight: math.min(650.0, math.max(0.0, screen.height - 60)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 16, 10, 8),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Edit document details',
                      style: TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close edit details',
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
            ),
            Flexible(
              fit: FlexFit.loose,
              child: Form(
                key: _formKey,
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(22, 8, 22, 18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 20,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8FAF8),
                          border: Border.all(color: _documentsBorder),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.description_outlined,
                              color: _documentsGreen,
                              size: 26,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Attached document',
                                    style: TextStyle(
                                      color: _documentsMuted,
                                      fontSize: 11,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    widget.document.originalFilename,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: _documentsGreen,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      _documentNameField(),
                      const SizedBox(height: 10),
                      TextFormField(
                        controller: _numberController,
                        maxLength: 100,
                        decoration: const InputDecoration(
                          labelText: 'Document number (optional)',
                          counterText: '',
                        ),
                      ),
                      const SizedBox(height: 14),
                      _datesSection(),
                      if (_error != null) ...[
                        const SizedBox(height: 8),
                        Text(
                          _error!,
                          style: const TextStyle(
                            color: Color(0xFFB3261E),
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 8, 22, 18),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Cancel'),
                  ),
                  const SizedBox(width: 12),
                  FilledButton(
                    onPressed: _save,
                    child: const Text('Save changes'),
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

String _formatDate(DateTime date) =>
    '${date.day.toString().padLeft(2, '0')}/'
    '${date.month.toString().padLeft(2, '0')}/${date.year}';

String _extension(String filename) {
  final separator = filename.lastIndexOf('.');
  return separator < 0 ? '' : filename.substring(separator + 1).toLowerCase();
}

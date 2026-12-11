import 'dart:io';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:ride_sharing_user_app/common_widgets/app_bar_widget.dart';
import 'package:ride_sharing_user_app/common_widgets/button_widget.dart';
import 'package:ride_sharing_user_app/helper/display_helper.dart';
import 'package:ride_sharing_user_app/helper/id_card_ocr_helper.dart';
import 'package:ride_sharing_user_app/util/dimensions.dart';
import 'package:ride_sharing_user_app/util/styles.dart';

class SmartCardReviewScreen extends StatefulWidget {
  final XFile initialImage;
  final IdCardOcrResult initialResult;
  final Future<void> Function(IdCardOcrResult confirmed)? onConfirm;

  const SmartCardReviewScreen({
    super.key,
    required this.initialImage,
    required this.initialResult,
    this.onConfirm,
  });

  @override
  State<SmartCardReviewScreen> createState() => _SmartCardReviewScreenState();
}

class _SmartCardReviewScreenState extends State<SmartCardReviewScreen> {
  late XFile _currentImage;
  bool _isScanning = false;
  bool _isSaving = false;

  late final TextEditingController _firstNameCtrl;
  late final TextEditingController _restNameCtrl;
  late final TextEditingController _nationalIdCtrl;
  late final TextEditingController _addressCtrl;
  late final TextEditingController _birthDateCtrl;
  late final TextEditingController _issueDateCtrl;
  late final TextEditingController _expiryCtrl;
  late final TextEditingController _factoryCtrl;
  late final TextEditingController _rawTextCtrl;

  String _gender = '';
  DateTime? _expiryDate;

  final List<TextEditingController> _extraIdCtrls = [];
  final List<TextEditingController> _phoneCtrls = [];
  final List<TextEditingController> _dateCtrls = [];
  final List<TextEditingController> _serialCtrls = [];
  final List<TextEditingController> _otherLineCtrls = [];

  @override
  void initState() {
    super.initState();
    _currentImage = widget.initialImage;
    _firstNameCtrl = TextEditingController();
    _restNameCtrl = TextEditingController();
    _nationalIdCtrl = TextEditingController();
    _addressCtrl = TextEditingController();
    _birthDateCtrl = TextEditingController();
    _issueDateCtrl = TextEditingController();
    _expiryCtrl = TextEditingController();
    _factoryCtrl = TextEditingController();
    _rawTextCtrl = TextEditingController();
    _populateFromResult(widget.initialResult);
  }

  void _clearDynamicLists() {
    for (final list in [
      _extraIdCtrls,
      _phoneCtrls,
      _dateCtrls,
      _serialCtrls,
      _otherLineCtrls,
    ]) {
      for (final c in list) {
        c.dispose();
      }
      list.clear();
    }
  }

  void _populateFromResult(IdCardOcrResult result) {
    _clearDynamicLists();
    _firstNameCtrl.text = result.firstName ?? '';
    _restNameCtrl.text = result.restName ?? '';
    _nationalIdCtrl.text = result.nationalId != null
        ? IdCardOcrHelper.toArabicIndicDigits(result.nationalId!)
        : '';
    _addressCtrl.text = result.address ?? '';
    _gender = result.gender ?? '';
    _birthDateCtrl.text = result.birthDate != null
        ? _formatDate(result.birthDate!)
        : '';
    _issueDateCtrl.text = result.issueDate != null
        ? _formatDate(result.issueDate!)
        : '';
    _expiryDate = result.expiryDate;
    _expiryCtrl.text = result.expiryDate != null
        ? _formatDate(result.expiryDate!)
        : '';
    _factoryCtrl.text = result.factoryNumber ?? '';
    _rawTextCtrl.text = result.rawText;

    for (final id in result.allIds) {
      if (id != result.nationalId) {
        _extraIdCtrls.add(TextEditingController(text: id));
      }
    }
    for (final phone in result.phoneNumbers) {
      _phoneCtrls.add(TextEditingController(text: phone));
    }
    for (final dt in result.dates) {
      if (dt != _expiryCtrl.text) {
        _dateCtrls.add(TextEditingController(text: dt));
      }
    }
    for (final serial in result.serialNumbers) {
      _serialCtrls.add(TextEditingController(text: serial));
    }
    for (final line in result.otherLines) {
      _otherLineCtrls.add(TextEditingController(text: line));
    }
  }

  String _formatDate(DateTime dt) =>
      '${dt.year.toString().padLeft(4, '0')}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';

  @override
  void dispose() {
    _firstNameCtrl.dispose();
    _restNameCtrl.dispose();
    _nationalIdCtrl.dispose();
    _addressCtrl.dispose();
    _birthDateCtrl.dispose();
    _issueDateCtrl.dispose();
    _expiryCtrl.dispose();
    _factoryCtrl.dispose();
    _rawTextCtrl.dispose();
    _clearDynamicLists();
    super.dispose();
  }

  Future<void> _rescan(ImageSource source) async {
    try {
      final XFile? picked = await ImagePicker().pickImage(
        source: source,
        maxWidth: 2560,
        maxHeight: 2560,
        imageQuality: 95,
      );
      if (picked == null) return;
      setState(() {
        _currentImage = picked;
        _isScanning = true;
      });
      final result = await IdCardOcrHelper.extractFromImage(picked);
      if (!mounted) return;
      setState(() {
        _populateFromResult(result);
        _isScanning = false;
      });
      if (!result.hasData) {
        showCustomSnackBar('id_ocr_not_detected'.tr);
      } else {
        showCustomSnackBar('id_data_filled_check'.tr, isError: false);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isScanning = false);
        showCustomSnackBar('id_ocr_not_detected'.tr);
      }
    }
  }

  Future<void> _pickExpiryDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _expiryDate ?? now.add(const Duration(days: 365)),
      firstDate: DateTime(2000),
      lastDate: DateTime(2099),
    );
    if (picked != null && mounted) {
      setState(() {
        _expiryDate = picked;
        _expiryCtrl.text = _formatDate(picked);
      });
    }
  }

  Future<void> _confirmAndSave() async {
    setState(() => _isSaving = true);
    try {
      final String first = _firstNameCtrl.text.trim();
      final String rest = _restNameCtrl.text.trim();
      final String full = [first, rest].where((e) => e.isNotEmpty).join(' ');
      final String normalizedId =
          IdCardOcrHelper.normalizeDigits(_nationalIdCtrl.text)
              .replaceAll(RegExp(r'\D'), '');
      final DateTime? parsedExpiry = _expiryDate ??
          DateTime.tryParse(_expiryCtrl.text.trim());

      final confirmed = IdCardOcrResult(
        nationalId: normalizedId.isEmpty ? null : normalizedId,
        birthDate: DateTime.tryParse(_birthDateCtrl.text.trim()),
        issueDate: DateTime.tryParse(_issueDateCtrl.text.trim()),
        expiryDate: parsedExpiry,
        fullName: full.isEmpty ? null : full,
        firstName: first.isEmpty ? null : first,
        restName: rest.isEmpty ? null : rest,
        address: _addressCtrl.text.trim().isEmpty
            ? null
            : _addressCtrl.text.trim(),
        gender: _gender.isEmpty ? null : _gender,
        factoryNumber: _factoryCtrl.text.trim().isEmpty
            ? null
            : _factoryCtrl.text.trim(),
        allIds: [
          if (normalizedId.isNotEmpty) normalizedId,
          ..._extraIdCtrls
              .map((c) => c.text.trim())
              .where((t) => t.isNotEmpty),
        ],
        phoneNumbers: _phoneCtrls
            .map((c) => c.text.trim())
            .where((t) => t.isNotEmpty)
            .toList(),
        dates: [
          if (_expiryCtrl.text.trim().isNotEmpty) _expiryCtrl.text.trim(),
          ..._dateCtrls.map((c) => c.text.trim()).where((t) => t.isNotEmpty),
        ],
        serialNumbers: _serialCtrls
            .map((c) => c.text.trim())
            .where((t) => t.isNotEmpty)
            .toList(),
        otherLines: _otherLineCtrls
            .map((c) => c.text.trim())
            .where((t) => t.isNotEmpty)
            .toList(),
        rawText: _rawTextCtrl.text,
      );

      if (widget.onConfirm != null) {
        await widget.onConfirm!(confirmed);
      }
      if (mounted) {
        Get.back(result: confirmed);
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Widget _buildField(
    String label,
    TextEditingController controller, {
    int maxLines = 1,
    TextInputType keyboardType = TextInputType.text,
    VoidCallback? onRemove,
    VoidCallback? onTap,
    bool readOnly = false,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextFormField(
        controller: controller,
        maxLines: maxLines,
        keyboardType: keyboardType,
        readOnly: readOnly,
        onTap: onTap,
        style: textRegular.copyWith(fontSize: Dimensions.fontSizeDefault),
        decoration: InputDecoration(
          labelText: label,
          filled: true,
          fillColor: Theme.of(context).cardColor,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          suffixIcon: onRemove != null
              ? IconButton(
                  icon: const Icon(Icons.close, size: 18),
                  onPressed: onRemove,
                )
              : null,
        ),
      ),
    );
  }

  Widget _sectionTitle(String title, {VoidCallback? onAdd}) {
    return Padding(
      padding: const EdgeInsets.only(top: 12, bottom: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            title,
            style: textBold.copyWith(
              fontSize: Dimensions.fontSizeDefault,
              color: Theme.of(context).primaryColor,
            ),
          ),
          if (onAdd != null)
            TextButton.icon(
              onPressed: onAdd,
              icon: const Icon(Icons.add, size: 18),
              label: Text('add'.tr),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBarWidget(
        title: 'review_card_data'.tr,
        showBackButton: true,
        regularAppbar: true,
      ),
      body: _isScanning
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(Dimensions.paddingSizeDefault),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Image.file(
                            File(_currentImage.path),
                            height: 150,
                            width: double.infinity,
                            fit: BoxFit.cover,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: () => _rescan(ImageSource.camera),
                                icon: const Icon(Icons.camera_alt_outlined,
                                    size: 18),
                                label: Text('take_photo'.tr),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: () => _rescan(ImageSource.gallery),
                                icon: const Icon(Icons.photo_library_outlined,
                                    size: 18),
                                label: Text('choose_from_gallery'.tr),
                              ),
                            ),
                          ],
                        ),
                        _sectionTitle('primary_card_info'.tr),
                        _buildField('id_first_name'.tr, _firstNameCtrl),
                        _buildField('id_rest_of_name'.tr, _restNameCtrl),
                        _buildField(
                          'id_national_number'.tr,
                          _nationalIdCtrl,
                          keyboardType: TextInputType.number,
                        ),
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: DropdownButtonFormField<String>(
                            value: _gender.isEmpty ? null : _gender,
                            decoration: InputDecoration(
                              labelText: 'id_gender'.tr,
                              filled: true,
                              fillColor: Theme.of(context).cardColor,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            items: ['male', 'female']
                                .map((g) => DropdownMenuItem(
                                      value: g,
                                      child: Text(g.tr),
                                    ))
                                .toList(),
                            onChanged: (v) {
                              if (v != null) setState(() => _gender = v);
                            },
                          ),
                        ),
                        _buildField(
                          'id_residence'.tr,
                          _addressCtrl,
                          maxLines: 2,
                        ),
                        _buildField('birth_date'.tr, _birthDateCtrl),
                        _buildField('issue_date'.tr, _issueDateCtrl),
                        _buildField(
                          'id_expiry'.tr,
                          _expiryCtrl,
                          readOnly: true,
                          onTap: _pickExpiryDate,
                        ),
                        _buildField('factory_number'.tr, _factoryCtrl),
                        if (_phoneCtrls.isNotEmpty) ...[
                          _sectionTitle('phone'.tr),
                          ...List.generate(
                            _phoneCtrls.length,
                            (i) => _buildField(
                              '${'phone'.tr} ${i + 1}',
                              _phoneCtrls[i],
                              keyboardType: TextInputType.phone,
                              onRemove: () => setState(() {
                                _phoneCtrls.removeAt(i).dispose();
                              }),
                            ),
                          ),
                        ],
                        if (_serialCtrls.isNotEmpty) ...[
                          _sectionTitle('serial_numbers'.tr),
                          ...List.generate(
                            _serialCtrls.length,
                            (i) => _buildField(
                              '${'serial_numbers'.tr} ${i + 1}',
                              _serialCtrls[i],
                              onRemove: () => setState(() {
                                _serialCtrls.removeAt(i).dispose();
                              }),
                            ),
                          ),
                        ],
                        if (_extraIdCtrls.isNotEmpty) ...[
                          _sectionTitle('other_ids'.tr),
                          ...List.generate(
                            _extraIdCtrls.length,
                            (i) => _buildField(
                              '${'other_ids'.tr} ${i + 1}',
                              _extraIdCtrls[i],
                              onRemove: () => setState(() {
                                _extraIdCtrls.removeAt(i).dispose();
                              }),
                            ),
                          ),
                        ],
                        if (_dateCtrls.isNotEmpty) ...[
                          _sectionTitle('other_dates'.tr),
                          ...List.generate(
                            _dateCtrls.length,
                            (i) => _buildField(
                              '${'other_dates'.tr} ${i + 1}',
                              _dateCtrls[i],
                              onRemove: () => setState(() {
                                _dateCtrls.removeAt(i).dispose();
                              }),
                            ),
                          ),
                        ],
                        _sectionTitle(
                          'other_extracted_info'.tr,
                          onAdd: () => setState(() {
                            _otherLineCtrls.add(TextEditingController());
                          }),
                        ),
                        ...List.generate(
                          _otherLineCtrls.length,
                          (i) => _buildField(
                            '${'field'.tr} ${i + 1}',
                            _otherLineCtrls[i],
                            onRemove: () => setState(() {
                              _otherLineCtrls.removeAt(i).dispose();
                            }),
                          ),
                        ),
                        ExpansionTile(
                          title: Text('raw_ocr_text'.tr, style: textMedium),
                          children: [
                            _buildField(
                              'raw_ocr_text'.tr,
                              _rawTextCtrl,
                              maxLines: 6,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(Dimensions.paddingSizeDefault),
                  child: _isSaving
                      ? const Center(child: CircularProgressIndicator())
                      : ButtonWidget(
                          buttonText: 'confirm_and_save'.tr,
                          radius: 15,
                          onPressed: _confirmAndSave,
                        ),
                ),
              ],
            ),
    );
  }
}

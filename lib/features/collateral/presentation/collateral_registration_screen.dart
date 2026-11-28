import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:uuid/uuid.dart';
import 'package:credit_system/core/data/local/app_database.dart';
import 'package:credit_system/core/money/money.dart';
import 'package:credit_system/core/storage/photo_storage_service.dart';
import 'package:credit_system/features/auth/domain/models/app_user.dart';
import 'package:credit_system/features/collateral/data/daos/collateral_dao.dart';
import 'package:credit_system/features/collateral/data/daos/collateral_photo_exception_dao.dart';
import 'package:credit_system/features/collateral/domain/models/collateral_item.dart';
import 'package:credit_system/features/collateral/domain/models/collateral_photo_exception.dart';
import 'package:credit_system/features/customers/domain/services/customer_photo_compressor.dart';

/// Collateral registration screen (Story 3.4).
///
/// Single-item registration flow: fill in the reference, category, weight
/// (optional) and estimated value, tap "Register Item", and the route closes
/// with the created [CollateralItem] as its result. The calling flow (credit
/// origination) reloads its receipt list and confirms the registration — the
/// confirmation belongs on the landing screen, not on one that has just
/// unmounted.
///
/// - Shop-scoped validation and tenant isolation (tenant resolved from the
///   authenticated [currentUser]; never typed into the form)
/// - Customer and credit ids are resolved automatically: the borrower's
///   customers-table auto-increment id is supplied by the calling flow, and
///   the credit id is auto-generated (UUIDv4) and bound to the items by the
///   credit origination transaction — neither is shown as a form field
class CollateralRegistrationScreen extends StatefulWidget {
  const CollateralRegistrationScreen({
    super.key,
    required this.currentUser,
    required this.customerId,
    this.creditId,
    this.database,
  });

  /// The authenticated actor registering the item.
  final AppUser currentUser;

  /// The borrower this collateral is registered for.
  ///
  /// Resolved by the calling flow from the customers table's auto-increment
  /// primary key (the customer who gets the credit) — never typed into the
  /// form. The customers table assigns the id automatically on insert.
  final int customerId;

  /// Optional credit the item is pledged to.
  ///
  /// Normally `null` at registration time: the credit does not exist yet.
  /// The credit origination transaction auto-generates the credit id
  /// (UUIDv4) and binds the pledged items to it automatically.
  final String? creditId;

  /// Optional injected [AppDatabase] for testing. When omitted, the screen
  /// opens its own database connection via `AppDatabase()`.
  final AppDatabase? database;

  @override
  State<CollateralRegistrationScreen> createState() =>
      CollateralRegistrationScreenState();
}

class CollateralRegistrationScreenState
    extends State<CollateralRegistrationScreen> {
  final _formKey = GlobalKey<FormState>();

  final _itemReferenceController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _conditionController = TextEditingController();
  final _weightController = TextEditingController();
  final _estimatedValueController = TextEditingController();

  /// Currently selected collateral category (selection tags).
  CollateralItemCategory? _selectedCategory;

  /// Compressed photo bytes ready for sandbox storage (null = no photo captured).
  Uint8List? _compressedPhotoBytes;

  /// Compression result (hash, dimensions) for the captured photo, or null.
  CompressedPhotoResult? _compressionResult;

  /// Sandbox-relative URI for the captured photo, or null.
  String? _photoUri;

  /// SHA-256 hash of the captured photo, or null.
  String? _photoHash;

  /// Approved photo exception ID (single-use), consumed at registration.
  String? _approvedExceptionId;

  /// Exception request reason entered by staff, or null.
  String? _exceptionReason;

  /// Whether an exception request is pending submission (awaiting owner decision).
  bool _exceptionPending = false;

  bool _isLoading = false;
  String? _statusMessage;

  CollateralDao _buildDao(AppDatabase db) => CollateralDao(db);

  /// Photo exception DAO (strictly shop-scoped).
  CollateralPhotoExceptionDao _buildExceptionDao(AppDatabase db) =>
      CollateralPhotoExceptionDao(db);

  @override
  void initState() {
    super.initState();
    _itemReferenceController.addListener(_checkForApprovedException);
  }

  /// Checks for an approved (consumable) exception for the current item
  /// reference and updates [_approvedExceptionId] accordingly.
  Future<void> _checkForApprovedException() async {
    final itemRef = _itemReferenceController.text.trim();
    if (itemRef.isEmpty) {
      if (_approvedExceptionId != null) {
        setState(() => _approvedExceptionId = null);
      }
      return;
    }
    try {
      final db = widget.database ?? AppDatabase();
      final exceptionDao = _buildExceptionDao(db);
      final exceptions = await exceptionDao.getExceptionsByCollateralItemId(
        widget.currentUser.shopId,
        itemRef,
      );
      final approved = exceptions
          .where((e) => e.status == CollateralPhotoExceptionStatus.approved)
          .firstOrNull;
      if (!mounted) return;
      setState(() {
        _approvedExceptionId = approved?.id;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _statusMessage = 'Failed to check for approved exceptions: $e';
      });
    }
  }

  /// Photo storage service (sandboxed, tenant-bound).
  final PhotoStorageService _storageService = PhotoStorageService();

  /// Photo compressor (≤1600px, JPEG, ≤500 KB hard ceiling).
  final CustomerPhotoCompressor _compressor = CustomerPhotoCompressor();

  /// Returns true when the item has either a captured photo or an approved
  /// exception that can be consumed at registration.
  bool get _hasPhotoOrApprovedException {
    if (_compressedPhotoBytes != null && _photoHash != null) return true;
    if (_approvedExceptionId != null) return true;
    return false;
  }

  /// Parses the (optional) weight field.
  ///
  /// Returns `null` when the field is blank (weight is optional). Throws
  /// [CollateralItemValidationException] on invalid input; callers should
  /// catch it and show the message.
  int? _parseWeight() {
    final text = _weightController.text.trim();
    if (text.isEmpty) {
      return null; // Optional: no weight recorded.
    }
    return CollateralItem.parseWeightGrams(text);
  }

  /// Parses the estimated value field and returns cents, or shows an error.
  int? _parseEstimatedValue() {
    final text = _estimatedValueController.text.trim();
    if (text.isEmpty) {
      setState(() => _statusMessage = 'Estimated value is required');
      return null;
    }
    try {
      final money = Money.parse(text);
      return money.minorUnits;
    } catch (e) {
      setState(() => _statusMessage = 'Invalid estimated value: $e');
      return null;
    }
  }

  /// Returns the trimmed text, or `null` when it is blank. Used for the
  /// optional free-text fields.
  static String? _nullIfBlank(String value) {
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  /// Resolves the selected category tag, or shows an error when none is
  /// selected.
  CollateralItemCategory? _parseCategory() {
    final category = _selectedCategory;
    if (category == null) {
      setState(() => _statusMessage = 'Category is required');
      return null;
    }
    return category;
  }

  Future<void> _registerItem() async {
    if (!_formKey.currentState!.validate()) return;

    // --- Photo gate (Story 3.6, FR-15): every attached item receipt must have
    // at least one photograph unless an approved owner exception exists. ---
    if (!_hasPhotoOrApprovedException) {
      setState(() {
        _statusMessage =
            'Every item receipt must have at least one photograph.';
      });
      return;
    }

    int? weightMg;
    try {
      weightMg = _parseWeight();
    } on CollateralItemValidationException catch (e) {
      setState(() => _statusMessage = e.message);
      return;
    }

    final valueCents = _parseEstimatedValue();
    if (valueCents == null) return;

    final customerId = widget.customerId;
    if (customerId <= 0) {
      setState(
        () => _statusMessage =
            'A valid customer context is required to register collateral',
      );
      return;
    }

    final category = _parseCategory();
    if (category == null) return;

    setState(() {
      _isLoading = true;
      _statusMessage = null;
    });

    try {
      final db = widget.database ?? AppDatabase();
      final dao = _buildDao(db);

      // --- Photo path: compress, save to sandbox, persist metadata only. ---
      String? savedPhotoUri = _photoUri;
      String? savedPhotoHash = _photoHash;
      if (_compressedPhotoBytes != null && _photoUri == null) {
        savedPhotoUri = await _storageService.saveCustomerPhoto(
          shopId: widget.currentUser.shopId,
          customerId: customerId.toString(),
          bytes: _compressedPhotoBytes!,
        );
        savedPhotoHash = _compressionResult?.sha256Hash ?? _photoHash;
      }

      // --- Exception path: consume an approved exception single-use. ---
      if (_approvedExceptionId != null) {
        final exceptionDao = _buildExceptionDao(db);
        final exception = await exceptionDao.getExceptionById(
          widget.currentUser.shopId,
          _approvedExceptionId!,
        );
        if (exception != null) {
          await exceptionDao.consumeException(
            widget.currentUser.shopId,
            _approvedExceptionId!,
            collateralItemId: exception.collateralItemId,
          );
        }
      }

      final item = CollateralItem(
        id: _itemReferenceController.text.trim().isNotEmpty
            ? _itemReferenceController.text.trim()
            : String.fromEnvironment(
                'ITEM_ID',
                defaultValue: 'item-${DateTime.now().millisecondsSinceEpoch}',
              ),
        shopId: widget.currentUser.shopId,
        customerId: customerId,
        creditId: widget.creditId,
        itemReferenceId: _itemReferenceController.text.trim(),
        category: category,
        description: _nullIfBlank(_descriptionController.text),
        conditionGrade: _nullIfBlank(_conditionController.text),
        weightMilligrams: weightMg,
        estimatedValueCents: valueCents,
        photoUri: savedPhotoUri,
        photoHash: savedPhotoHash,
      );

      await dao.createCollateralItem(item);

      if (!mounted) return;
      // Hand the created receipt back to the caller and close this route; the
      // confirmation belongs on the screen the staff member lands on.
      Navigator.of(context).pop(item);
    } catch (e) {
      setState(() {
        _isLoading = false;
        _statusMessage = 'Registration failed: $e';
      });
    }
  }

  /// Test-only: injects compressed photo bytes without going through the
  /// image picker. Used by widget tests to simulate a captured photo.
  @visibleForTesting
  void setTestPhotoBytes(Uint8List bytes) {
    setState(() {
      _compressedPhotoBytes = bytes;
      _photoHash = 'test-hash-${bytes.length}';
      _photoUri = 'test-photo-uri';
      _statusMessage = null;
    });
  }

  /// Captures or selects a photo from the device, compresses it, and stores
  /// the result for later sandbox persistence at registration.
  Future<void> _capturePhoto(ImageSource source) async {
    try {
      final picker = ImagePicker();
      final pickedFile = await picker.pickImage(
        source: source,
        maxWidth: CustomerPhotoCompressor.maxDimension.toDouble(),
        maxHeight: CustomerPhotoCompressor.maxDimension.toDouble(),
        imageQuality: 85,
      );
      if (pickedFile == null) return; // User cancelled.

      final rawBytes = await pickedFile.readAsBytes();
      final compressed = await _compressor.compress(rawBytes);

      setState(() {
        _compressedPhotoBytes = compressed.bytes;
        _compressionResult = compressed;
        _photoUri = null; // Will be saved at registration time.
        _photoHash = compressed.sha256Hash;
        _approvedExceptionId = null; // Photo clears any pending exception.
        _exceptionReason = null;
        _exceptionPending = false;
        _statusMessage = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _statusMessage = 'Photo capture failed: $e';
      });
    }
  }

  /// Shows a photo source picker (camera or gallery) bottom sheet.
  Future<void> _showPhotoSourcePicker() async {
    await showModalBottomSheet(
      context: context,
      builder: (context) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt),
              title: const Text('Take Photo'),
              onTap: () {
                Navigator.pop(context);
                _capturePhoto(ImageSource.camera);
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_library),
              title: const Text('Choose from Gallery'),
              onTap: () {
                Navigator.pop(context);
                _capturePhoto(ImageSource.gallery);
              },
            ),
          ],
        ),
      ),
    );
  }

  /// Requests a photo exception from the Shop Owner (mandatory reason).
  /// The item submission is held in Pending Owner Approval until decided.
  Future<void> _requestPhotoException() async {
    final reasonController = TextEditingController(text: _exceptionReason);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Request Photo Exception'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Explain why this item cannot be photographed. '
                'A Shop Owner must approve before the item can be registered.',
              ),
              const SizedBox(height: 16),
              TextField(
                controller: reasonController,
                decoration: const InputDecoration(
                  labelText: 'Reason (mandatory)',
                  hintText: 'e.g. camera malfunction, damaged item surface',
                  border: OutlineInputBorder(),
                ),
                maxLines: 3,
                onChanged: (_) => setDialogState(() {}),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: reasonController.text.trim().isNotEmpty
                  ? () => Navigator.pop(context, true)
                  : null,
              child: const Text('Request'),
            ),
          ],
        ),
      ),
    );
    if (confirmed == true && !mounted) return;
    if (confirmed == true) {
      final reason = reasonController.text.trim();
      setState(() {
        _exceptionReason = reason;
        _compressedPhotoBytes = null; // Exception clears any pending photo.
        _compressionResult = null;
        _photoUri = null;
        _photoHash = null;
        _approvedExceptionId = null; // Will be set after DAO insert.
        _exceptionPending = true;
        _statusMessage = null;
      });

      try {
        final db = widget.database ?? AppDatabase();
        final exceptionDao = _buildExceptionDao(db);
        final itemRef = _itemReferenceController.text.trim().isNotEmpty
            ? _itemReferenceController.text.trim()
            : 'item-${DateTime.now().millisecondsSinceEpoch}';
        final exception = CollateralPhotoException(
          id: const Uuid().v4(),
          shopId: widget.currentUser.shopId,
          collateralItemId: itemRef,
          requestedByUserId: widget.currentUser.id,
          requestReason: reason,
        );
        await exceptionDao.createException(exception);

        // Emit Category 3 audit event for the exception request (FR-31).
        await exceptionDao.emitExceptionAuditEvent(
          shopId: widget.currentUser.shopId,
          exceptionId: exception.id,
          collateralItemId: exception.collateralItemId,
          action: 'request',
          actorId: widget.currentUser.id,
          reason: reason,
        );

        if (!mounted) return;
        setState(() {
          _approvedExceptionId = null;
          _exceptionPending = true;
          _statusMessage =
              'Photo exception submitted. Awaiting Shop Owner decision.';
        });
      } catch (e) {
        if (!mounted) return;
        setState(() {
          _exceptionPending = false;
          _statusMessage = 'Exception request failed: $e';
        });
      }
    }
  }

  @override
  void dispose() {
    _itemReferenceController.dispose();
    _descriptionController.dispose();
    _conditionController.dispose();
    _weightController.dispose();
    _estimatedValueController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Collateral Registration')),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Register Collateral Item',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 16),

                // Status / error messages
                if (_statusMessage != null) ...[
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.red.withValues(alpha: 0.15),
                      border: Border.all(color: Colors.red),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      _statusMessage!,
                      style: TextStyle(color: Colors.red.shade800),
                    ),
                  ),
                  const SizedBox(height: 16),
                ],

                // --- Photo capture section (Story 3.6, FR-15) ---
                if (_compressedPhotoBytes != null && _photoHash != null) ...[
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Captured Photograph',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 8),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: Image.memory(
                              _compressedPhotoBytes!,
                              height: 160,
                              width: 160,
                              fit: BoxFit.cover,
                              errorBuilder: (context, error, stackTrace) =>
                                  const Icon(Icons.broken_image),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'SHA-256: $_photoHash',
                            style: const TextStyle(
                              fontSize: 11,
                              fontFamily: 'monospace',
                            ),
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              OutlinedButton.icon(
                                icon: const Icon(Icons.delete),
                                label: const Text('Remove Photo'),
                                onPressed: () {
                                  setState(() {
                                    _compressedPhotoBytes = null;
                                    _compressionResult = null;
                                    _photoUri = null;
                                    _photoHash = null;
                                    _statusMessage = null;
                                  });
                                },
                              ),
                              OutlinedButton.icon(
                                icon: const Icon(Icons.camera_alt),
                                label: const Text('Replace Photo'),
                                onPressed: _showPhotoSourcePicker,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                ] else if (_exceptionPending) ...[
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.amber.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Photo Exception Pending',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Photo exception submitted — awaiting Shop Owner decision. Item submission is blocked until approved or rejected.',
                          style: TextStyle(fontSize: 13),
                        ),
                        const SizedBox(height: 8),
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton(
                            onPressed: () {
                              setState(() {
                                _approvedExceptionId = null;
                                _exceptionReason = null;
                                _exceptionPending = false;
                                _statusMessage = null;
                              });
                            },
                            child: const Text('Cancel Request'),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                ] else ...[
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Item Photograph (Required)',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            'Every item receipt must have at least one photograph. Capture a photo or request an owner approved exception if capture is impossible.',
                            style: TextStyle(fontSize: 13),
                          ),
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              ElevatedButton.icon(
                                icon: const Icon(Icons.camera_alt),
                                label: const Text('Take Photo'),
                                onPressed: () => _capturePhoto(ImageSource.camera),
                              ),
                              OutlinedButton.icon(
                                icon: const Icon(Icons.photo_library),
                                label: const Text('Choose from Gallery'),
                                onPressed: () => _capturePhoto(ImageSource.gallery),
                              ),
                              OutlinedButton.icon(
                                icon: const Icon(Icons.error_outline),
                                label: const Text('Request Exception'),
                                onPressed: _requestPhotoException,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                ],

                TextFormField(
                  controller: _itemReferenceController,
                  decoration: const InputDecoration(
                    labelText: 'Item Reference ID',
                    hintText: 'e.g. COLL-001',
                    border: OutlineInputBorder(),
                  ),
                  validator: (v) => v == null || v.trim().isEmpty
                      ? 'Item reference ID is required'
                      : null,
                ),
                const SizedBox(height: 12),

                const Text(
                  'Category',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: CollateralItemCategory.values
                      .map(
                        (category) => ChoiceChip(
                          key: Key('category_chip_${category.value}'),
                          label: Text(category.label),
                          selected: _selectedCategory == category,
                          onSelected: (_) =>
                              setState(() => _selectedCategory = category),
                        ),
                      )
                      .toList(),
                ),
                const SizedBox(height: 12),

                TextFormField(
                  controller: _descriptionController,
                  decoration: const InputDecoration(
                    labelText: 'Description (optional)',
                    hintText: 'e.g. 22K gold necklace with pendant',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),

                TextFormField(
                  controller: _conditionController,
                  decoration: const InputDecoration(
                    labelText: 'Condition Grade (optional)',
                    hintText: 'e.g. Like New, Good, Fair, Poor',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),

                TextFormField(
                  controller: _weightController,
                  decoration: const InputDecoration(
                    labelText: 'Weight (grams, optional)',
                    hintText: 'e.g. 5.5',
                    border: OutlineInputBorder(),
                  ),
                  keyboardType: TextInputType.number,
                  validator: (v) {
                    final text = v?.trim() ?? '';
                    if (text.isEmpty) return null; // Optional.
                    try {
                      CollateralItem.parseWeightGrams(text);
                    } catch (e) {
                      return 'Invalid weight: $e';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),

                TextFormField(
                  controller: _estimatedValueController,
                  decoration: const InputDecoration(
                    labelText: 'Estimated Value (LKR)',
                    hintText: 'e.g. 15000.00',
                    border: OutlineInputBorder(),
                  ),
                  keyboardType: TextInputType.number,
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) {
                      return 'Estimated value is required';
                    }
                    try {
                      Money.parse(v.trim());
                    } catch (e) {
                      return 'Invalid value: $e';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 20),

                SizedBox(
                  width: double.infinity,
                  child: GestureDetector(
                    key: const Key('register_collateral_button'),
                    onTap: _isLoading ? null : _registerItem,
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.blue,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      alignment: Alignment.center,
                      child: _isLoading
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text(
                              'Register Item',
                              style: TextStyle(color: Colors.white),
                            ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

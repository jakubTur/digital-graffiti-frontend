import 'package:flutter/material.dart';
import 'package:frontend/features/auth/domain/repositories/user_repository.dart';

import '../../../core/widgets/custom_button.dart';
import '../../../core/widgets/custom_text_field.dart';

class ReportFormUi extends StatefulWidget {
  const ReportFormUi({
    super.key,
    required this.reasons,
    required this.onReturn,
    required this.repo,
    required this.userNickname,
  });

  final String userNickname;
  final List<String> reasons;
  final VoidCallback onReturn;
  final UserRepository repo;

  @override
  State<ReportFormUi> createState() => _ReportFormUiState();
}

class _ReportFormUiState extends State<ReportFormUi> {
  static const _otherOption = 'Other';

  final _otherController = TextEditingController();
  String? _selectedReason;
  String? _errorMessage;
  bool _isSubmitting = false;
  bool _hasReported = false;

  List<String> get _options => [
    ...widget.reasons.where(
          (reason) => reason.trim().toLowerCase() != _otherOption.toLowerCase(),
    ),
    _otherOption,
  ];

  bool get _canReport {
    if (_isSubmitting || _hasReported || _selectedReason == null) return false;
    return _selectedReason != _otherOption ||
        _otherController.text.trim().isNotEmpty;
  }

  @override
  void dispose() {
    _otherController.dispose();
    super.dispose();
  }

  Future<void> _report() async {
    if (!_canReport) return;

    final reason = _selectedReason == _otherOption
        ? _otherController.text.trim()
        : _selectedReason!;

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    try {
      await widget.repo.report(reason, widget.userNickname);
      if (!mounted) return;

      setState(() {
        _hasReported = true;
        _isSubmitting = false;
      });
    } catch (error) {
      debugPrint('Failed to report ${widget.userNickname}: $error');
      if (!mounted) return;

      setState(() {
        _isSubmitting = false;
        _errorMessage = 'Unable to send the report. Please try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Column(
            children: [
              Align(
                alignment: Alignment.topRight,
                child: IconButton(
                  onPressed: widget.onReturn,
                  iconSize: 40,
                  icon: const Icon(Icons.arrow_back, color: Colors.black),
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 480),
                      child: Padding(
                        padding: const EdgeInsets.only(top: 40),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          spacing: 20,
                          children: [
                            DropdownButtonFormField<String>(
                              value: _selectedReason,
                              decoration: InputDecoration(
                                labelText: 'Report reason',
                                labelStyle: const TextStyle(color: Colors.black),
                                filled: true,
                                fillColor: const Color(0xFFE6E0E9),
                                enabledBorder: const UnderlineInputBorder(
                                  borderSide: BorderSide(color: Colors.black),
                                ),
                                focusedBorder: const UnderlineInputBorder(
                                  borderSide: BorderSide(
                                    color: Colors.deepPurple,
                                  ),
                                ),
                              ),
                              items: _options
                                  .map(
                                    (reason) => DropdownMenuItem(
                                  value: reason,
                                  child: Text(reason),
                                ),
                              )
                                  .toList(),
                              onChanged: _hasReported
                                  ? null
                                  : (reason) {
                                setState(() {
                                  _selectedReason = reason;
                                  _errorMessage = null;
                                });
                              },
                            ),
                            if (_selectedReason == _otherOption)
                              CustomTextField(
                                controller: _otherController,
                                labelText: 'Describe the issue',
                                minLines: 3,
                                maxLines: 5,
                                onChanged: (_) => setState(() {}),
                              ),
                            if (_hasReported)
                              Text(
                                '${widget.userNickname} has been reported',
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: Colors.green,
                                  fontSize: 20,
                                ),
                              ),
                            if (_errorMessage != null)
                              Text(
                                _errorMessage!,
                                textAlign: TextAlign.center,
                                style: const TextStyle(color: Colors.red),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 480),
                  child: SizedBox(
                    width: double.infinity,
                    child: CustomButton(
                      text: _isSubmitting ? 'Reporting...' : 'Report',
                      onPressed: _canReport ? _report : null,
                      backgroundColor: Colors.red,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
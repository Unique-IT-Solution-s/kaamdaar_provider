
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../routes/app_routes.dart';
import '../services/auth_api_service.dart';

class OtpScreen extends StatefulWidget {
  final String mobileNumber;
  final String phone;
  final String sessionInfo;

  const OtpScreen({
    super.key,
    required this.mobileNumber,
    required this.phone,
    required this.sessionInfo,
  });

  @override
  State<OtpScreen> createState() => _OtpScreenState();
}

class _OtpScreenState extends State<OtpScreen> {
  static const Color primaryGreen = Color(0xFF16A376);

  final TextEditingController otpController =
      TextEditingController();

  final FocusNode otpFocusNode = FocusNode();

  Timer? countdownTimer;

  int remainingSeconds = 144;

  bool isVerifying = false;
  bool isResending = false;

  late String currentSessionInfo;

  @override
  void initState() {
    super.initState();

    currentSessionInfo = widget.sessionInfo;

    startTimer();
  }

  void startTimer() {
    countdownTimer?.cancel();

    countdownTimer = Timer.periodic(
      const Duration(seconds: 1),
      (timer) {
        if (!mounted) return;

        if (remainingSeconds > 0) {
          setState(() {
            remainingSeconds--;
          });
        } else {
          timer.cancel();
          setState(() {});
        }
      },
    );
  }

  String get formattedTime {
    final minutes =
        (remainingSeconds ~/ 60).toString().padLeft(2, '0');

    final seconds =
        (remainingSeconds % 60).toString().padLeft(2, '0');

    return '$minutes:$seconds';
  }

  void showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  // RESEND OTP API
  Future<void> resendOtp() async {
    if (remainingSeconds > 0 || isResending) return;

    setState(() {
      isResending = true;
    });

    try {
      final result = await AuthApiService.requestOtp(
        phone: widget.phone,
      );

      if (result['status'] != true) {
        throw Exception(
          result['message'] ?? 'Unable to resend OTP.',
        );
      }

      final newSessionInfo =
          result['sessionInfo']?.toString();

      if (newSessionInfo == null ||
          newSessionInfo.isEmpty ||
          newSessionInfo == 'null') {
        throw Exception('New session information not received.');
      }

      if (!mounted) return;

      setState(() {
        currentSessionInfo = newSessionInfo;
        remainingSeconds = 144;
        otpController.clear();
      });

      startTimer();

      showMessage('New OTP sent successfully.');
    } catch (e) {
      showMessage(
        e.toString().replaceFirst('Exception: ', ''),
      );
    } finally {
      if (mounted) {
        setState(() {
          isResending = false;
        });
      }
    }
  }

  // VERIFY OTP API
  Future<void> verifyOtp() async {
    final code = otpController.text.trim();

    if (code.length != 6) {
      showMessage('Please enter complete 6-digit OTP');
      return;
    }

    if (isVerifying) return;

    setState(() {
      isVerifying = true;
    });

    try {
      final result = await AuthApiService.verifyOtp(
        phone: widget.phone,
        sessionInfo: currentSessionInfo,
        code: code,
      );

      if (result['status'] != true) {
        throw Exception(
          result['message'] ?? 'OTP verification failed.',
        );
      }

      final data = result['data'];

      if (data is! Map) {
        throw Exception('Invalid login response.');
      }

      final user = data['user'];

      // Only Provider account is allowed.
      if (user is! Map || user['role'] != 'PROVIDER') {
        await AuthApiService.clearSession();

        throw Exception(
          'This account is not registered as a Provider.',
        );
      }

      final token = await AuthApiService.getAccessToken();

      if (token == null || token.isEmpty) {
        throw Exception('Access token not received.');
      }

      if (!mounted) return;

      countdownTimer?.cancel();

      Navigator.pushNamedAndRemoveUntil(
        context,
        AppRoutes.home,
        (route) => false,
      );
    } catch (e) {
      showMessage(
        e.toString().replaceFirst('Exception: ', ''),
      );
    } finally {
      if (mounted) {
        setState(() {
          isVerifying = false;
        });
      }
    }
  }

  @override
  void dispose() {
    countdownTimer?.cancel();
    otpController.dispose();
    otpFocusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF1FAF6),
      body: SafeArea(
        child: Column(
          children: [
            // Header
            Container(
              width: double.infinity,
              height: 95,
              color: Colors.white,
              child: Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(
                      Icons.arrow_back_ios_new,
                      color: primaryGreen,
                      size: 21,
                    ),
                  ),

                  const SizedBox(width: 8),

                  const Text(
                    'Verify OTP',
                    style: TextStyle(
                      fontSize: 23,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF303030),
                    ),
                  ),
                ],
              ),
            ),

            // OTP Content
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 22,
                ),
                child: Column(
                  children: [
                    const SizedBox(height: 28),

                    Text(
                      'We have send a 6-digit code to\n${widget.phone}',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 22,
                        height: 1.6,
                        color: Color(0xFF77717D),
                      ),
                    ),

                    const SizedBox(height: 18),

                    // OTP Boxes
                    GestureDetector(
                      onTap: () {
                        otpFocusNode.requestFocus();
                      },
                      child: SizedBox(
                        height: 46,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            Row(
                              mainAxisAlignment:
                                  MainAxisAlignment.center,
                              children: List.generate(6, (index) {
                                final digits = otpController.text;

                                final digit = index < digits.length
                                    ? digits[index]
                                    : '';

                                return Container(
                                  width: 38,
                                  height: 40,
                                  margin: const EdgeInsets.symmetric(
                                    horizontal: 4,
                                  ),
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: primaryGreen,
                                    borderRadius:
                                        BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    digit,
                                    style: const TextStyle(
                                      fontSize: 19,
                                      fontWeight: FontWeight.w600,
                                      color: Colors.white,
                                    ),
                                  ),
                                );
                              }),
                            ),

                            // Invisible input field
                            Positioned.fill(
                              child: Opacity(
                                opacity: 0,
                                child: TextField(
                                  controller: otpController,
                                  focusNode: otpFocusNode,
                                  keyboardType: TextInputType.number,
                                  maxLength: 6,
                                  showCursor: false,
                                  enableSuggestions: false,
                                  autocorrect: false,
                                  inputFormatters: [
                                    FilteringTextInputFormatter
                                        .digitsOnly,
                                  ],
                                  decoration: const InputDecoration(
                                    counterText: '',
                                    border: InputBorder.none,
                                  ),
                                  onChanged: (value) {
                                    setState(() {});
                                  },
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                    const SizedBox(height: 16),

                    // Resend Timer
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (remainingSeconds > 0) ...[
                          const Text(
                            'Resend OTP in ',
                            style: TextStyle(
                              color: Color(0xFF77717D),
                              fontSize: 16,
                            ),
                          ),

                          Text(
                            formattedTime,
                            style: const TextStyle(
                              color: Color(0xFF77717D),
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ] else
                          TextButton(
                            onPressed:
                                isResending ? null : resendOtp,
                            child: Text(
                              isResending
                                  ? 'Sending...'
                                  : 'Resend OTP',
                              style: const TextStyle(
                                color: primaryGreen,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                      ],
                    ),

                    const Spacer(),

                    // Continue Button
                    SizedBox(
                      width: double.infinity,
                      height: 46,
                      child: ElevatedButton(
                        onPressed:
                            isVerifying ? null : verifyOtp,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: primaryGreen,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(30),
                          ),
                        ),
                        child: isVerifying
                            ? const SizedBox(
                                height: 21,
                                width: 21,
                                child: CircularProgressIndicator(
                                  color: Colors.white,
                                  strokeWidth: 2,
                                ),
                              )
                            : const Text(
                                'Continue',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                      ),
                    ),

                    const SizedBox(height: 22),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

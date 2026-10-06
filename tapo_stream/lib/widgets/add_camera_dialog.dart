import 'package:flutter/material.dart';

import '../models/camera_model.dart';

class AddCameraDialog extends StatefulWidget {
  final CameraModel? camera;

  const AddCameraDialog({
    super.key,
    this.camera,
  });

  @override
  State<AddCameraDialog> createState() =>
      _AddCameraDialogState();
}

class _AddCameraDialogState
    extends State<AddCameraDialog> {
  final nameController = TextEditingController();

  final ipController = TextEditingController();

  final usernameController =
      TextEditingController();

  final passwordController =
      TextEditingController();

  bool obscurePassword = true;

  bool get isEditMode =>
      widget.camera != null;

  @override
  void initState() {
    super.initState();

    if (widget.camera != null) {
      nameController.text =
          widget.camera!.name;

      ipController.text =
          widget.camera!.ipAddress;

      usernameController.text =
          widget.camera!.username;

      passwordController.text =
          widget.camera!.password;
    }
  }

  @override
  void dispose() {
    nameController.dispose();
    ipController.dispose();
    usernameController.dispose();
    passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor:
          const Color(0xFF171D25),
      shape: RoundedRectangleBorder(
        borderRadius:
            BorderRadius.circular(24),
      ),
      child: SizedBox(
        width: 420,
        child: Padding(
          padding:
              const EdgeInsets.all(24),
          child: Column(
            mainAxisSize:
                MainAxisSize.min,
            children: [
              Text(
                isEditMode
                    ? 'Edit Camera'
                    : 'Add Camera',
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight:
                      FontWeight.bold,
                ),
              ),
              const SizedBox(
                height: 24,
              ),
              TextField(
                controller:
                    nameController,
                decoration:
                    const InputDecoration(
                  labelText:
                      'Camera Name',
                ),
              ),
              const SizedBox(
                height: 16,
              ),
              TextField(
                controller:
                    ipController,
                decoration:
                    const InputDecoration(
                  labelText:
                      'IP Address',
                ),
              ),
              const SizedBox(
                height: 16,
              ),
              TextField(
                controller:
                    usernameController,
                decoration:
                    const InputDecoration(
                  labelText:
                      'Username',
                ),
              ),
              const SizedBox(
                height: 16,
              ),
              TextField(
                controller:
                    passwordController,
                obscureText:
                    obscurePassword,
                decoration:
                    InputDecoration(
                  labelText:
                      'Password',
                  suffixIcon:
                      IconButton(
                    onPressed: () {
                      setState(() {
                        obscurePassword =
                            !obscurePassword;
                      });
                    },
                    icon: Icon(
                      obscurePassword
                          ? Icons
                              .visibility
                          : Icons
                              .visibility_off,
                    ),
                  ),
                ),
              ),
              const SizedBox(
                height: 24,
              ),
              Row(
                mainAxisAlignment:
                    MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () {
                      Navigator.pop(
                        context,
                      );
                    },
                    child: const Text(
                      'Cancel',
                    ),
                  ),
                  const SizedBox(
                    width: 10,
                  ),
                  ElevatedButton(
                    onPressed: () {
                      final camera =
                          CameraModel(
                        id: widget
                                .camera
                                ?.id ??
                            DateTime.now()
                                .millisecondsSinceEpoch
                                .toString(),
                        name:
                            nameController
                                .text
                                .trim(),
                        ipAddress:
                            ipController
                                .text
                                .trim(),
                        username:
                            usernameController
                                .text
                                .trim(),
                        password:
                            passwordController
                                .text
                                .trim(),
                      );

                      Navigator.pop(
                        context,
                        camera,
                      );
                    },
                    child: const Text(
                      'Save',
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
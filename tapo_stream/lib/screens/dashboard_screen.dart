import 'package:flutter/material.dart';

import '../models/camera_model.dart';
import '../storage/camera_storage.dart';
import '../theme/colors.dart';
import '../widgets/add_camera_dialog.dart';
import '../widgets/stream_view.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() =>
      _DashboardScreenState();
}

class _DashboardScreenState
    extends State<DashboardScreen> {
  List<CameraModel> cameras = [];

  CameraModel? selectedCamera;

  @override
  void initState() {
    super.initState();
    _loadCameras();
  }

  Future<void> _loadCameras() async {
    final loaded =
        await CameraStorage.loadCameras();

    setState(() {
      cameras = loaded;

      if (loaded.isNotEmpty) {
        selectedCamera = loaded.first;
      }
    });
  }

  Future<void> _addCamera() async {
    final result =
        await showDialog<CameraModel>(
      context: context,
      builder: (_) =>
          const AddCameraDialog(),
    );

    if (result == null) {
      return;
    }

    setState(() {
      cameras.add(result);

      selectedCamera ??= result;
    });

    await CameraStorage.saveCameras(
      cameras,
    );
  }

  Future<void> _editCamera(
    CameraModel camera,
  ) async {
    final updated =
        await showDialog<CameraModel>(
      context: context,
      builder: (_) => AddCameraDialog(
        camera: camera,
      ),
    );

    if (updated == null) {
      return;
    }

    final index = cameras.indexWhere(
      (c) => c.id == camera.id,
    );

    if (index < 0) {
      return;
    }

    setState(() {
      cameras[index] = updated;

      if (selectedCamera?.id ==
          camera.id) {
        selectedCamera = updated;
      }
    });

    await CameraStorage.saveCameras(
      cameras,
    );
  }

  Future<void> _deleteCamera(
    CameraModel camera,
  ) async {
    final confirmed =
        await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text(
            'Delete Camera',
          ),
          content: Text(
            '${camera.name} will be deleted.',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(
                  context,
                  false,
                );
              },
              child: const Text(
                'Cancel',
              ),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(
                  context,
                  true,
                );
              },
              child: const Text(
                'Delete',
              ),
            ),
          ],
        );
      },
    );

    if (confirmed != true) {
      return;
    }

    setState(() {
      cameras.removeWhere(
        (c) => c.id == camera.id,
      );

      if (selectedCamera?.id ==
          camera.id) {
        selectedCamera = cameras.isEmpty
            ? null
            : cameras.first;
      }
    });

    await CameraStorage.saveCameras(
      cameras,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor:
          AppColors.background,
      body: Row(
        children: [
          Container(
            width: 280,
            color: const Color(
              0xFF0E1318,
            ),
            child: Column(
              children: [
                const SizedBox(
                  height: 20,
                ),
                Padding(
                  padding:
                      const EdgeInsets.all(
                    16,
                  ),
                  child: Row(
                    children: [
                      Image.asset(
                        'assets/icons/app_icon.png',
                        width: 36,
                        height: 36,
                      ),
                      const SizedBox(
                        width: 12,
                      ),
                      const Text(
                        'TapoVision',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight:
                              FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
                const Divider(),
                Expanded(
                  child: ListView.builder(
                    itemCount:
                        cameras.length,
                    itemBuilder:
                        (context, index) {
                      final camera =
                          cameras[index];

                      final isSelected =
                          selectedCamera
                                  ?.id ==
                              camera.id;

                      return GestureDetector(
                        onTap: () {
                          setState(() {
                            selectedCamera =
                                camera;
                          });
                        },
                        onSecondaryTapDown:
                            (details) async {
                          final result =
                              await showMenu(
                            context:
                                context,
                            position:
                                RelativeRect.fromLTRB(
                              details
                                  .globalPosition
                                  .dx,
                              details
                                  .globalPosition
                                  .dy,
                              details
                                  .globalPosition
                                  .dx,
                              details
                                  .globalPosition
                                  .dy,
                            ),
                            items: const [
                              PopupMenuItem(
                                value:
                                    'edit',
                                child:
                                    Text(
                                  'Edit Camera',
                                ),
                              ),
                              PopupMenuItem(
                                value:
                                    'delete',
                                child:
                                    Text(
                                  'Delete Camera',
                                ),
                              ),
                            ],
                          );

                          if (result ==
                              'edit') {
                            await _editCamera(
                              camera,
                            );
                          }

                          if (result ==
                              'delete') {
                            await _deleteCamera(
                              camera,
                            );
                          }
                        },
                        child: Container(
                          margin:
                              const EdgeInsets.symmetric(
                            horizontal:
                                12,
                            vertical:
                                6,
                          ),
                          padding:
                              const EdgeInsets.all(
                            16,
                          ),
                          decoration:
                              BoxDecoration(
                            color:
                                isSelected
                                    ? AppColors
                                        .accent
                                        .withOpacity(
                                        0.15,
                                      )
                                    : AppColors
                                        .card,
                            border:
                                Border.all(
                              color:
                                  isSelected
                                      ? AppColors
                                          .accent
                                      : Colors
                                          .transparent,
                            ),
                            borderRadius:
                                BorderRadius.circular(
                              18,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment:
                                CrossAxisAlignment
                                    .start,
                            children: [
                              Text(
                                camera.name,
                                style:
                                    const TextStyle(
                                  fontWeight:
                                      FontWeight
                                          .bold,
                                ),
                              ),
                              const SizedBox(
                                height: 4,
                              ),
                              Text(
                                camera
                                    .ipAddress,
                                style:
                                    const TextStyle(
                                  color: AppColors
                                      .textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
                Padding(
                  padding:
                      const EdgeInsets.all(
                    16,
                  ),
                  child: SizedBox(
                    width:
                        double.infinity,
                    height: 46,
                    child:
                        ElevatedButton.icon(
                      onPressed:
                          _addCamera,
                      icon: const Icon(
                        Icons.add,
                      ),
                      label: const Text(
                        'Add Camera',
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding:
                  const EdgeInsets.all(
                24,
              ),
              child: selectedCamera ==
                      null
                  ? Container(
                      decoration:
                          BoxDecoration(
                        color:
                            AppColors.card,
                        borderRadius:
                            BorderRadius.circular(
                          28,
                        ),
                      ),
                      child:
                          const Center(
                        child: Text(
                          'Select a camera',
                        ),
                      ),
                    )
                  : StreamView(
                      rtspUrl:
                          selectedCamera!
                              .rtspUrl,
                    ),
            ),
          ),
          Container(
            width: 300,
            color: const Color(
              0xFF0E1318,
            ),
            child: Padding(
              padding:
                  const EdgeInsets.all(
                20,
              ),
              child: Column(
                children: [
                  _infoCard(
                    'Camera',
                    selectedCamera
                            ?.name ??
                        '--',
                  ),
                  const SizedBox(
                    height: 15,
                  ),
                  _infoCard(
                    'IP',
                    selectedCamera
                            ?.ipAddress ??
                        '--',
                  ),
                  const SizedBox(
                    height: 15,
                  ),
                  _infoCard(
                    'Status',
                    selectedCamera ==
                            null
                        ? 'None'
                        : 'Streaming',
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _infoCard(
    String title,
    String value,
  ) {
    return Container(
      width: double.infinity,
      margin:
          const EdgeInsets.only(
        bottom: 12,
      ),
      padding:
          const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius:
            BorderRadius.circular(
          18,
        ),
      ),
      child: Column(
        children: [
          Text(
            title,
            style: const TextStyle(
              color:
                  AppColors.textSecondary,
            ),
          ),
          const SizedBox(
            height: 8,
          ),
          Text(
            value,
            textAlign:
                TextAlign.center,
            style:
                const TextStyle(
              fontWeight:
                  FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}
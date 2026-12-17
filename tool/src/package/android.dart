import 'dart:io';

import 'package:fl_clash/common/release_asset.dart';

import 'context.dart';
import 'steps.dart';

const apkOutputPath = 'build/app/outputs/flutter-apk';
const androidAbi = 'arm64-v8a';
const androidFlutterTarget = 'android-arm64';
const flutterApkName = 'app-$androidAbi-release.apk';

TargetPlan planApk(PackageContext context) {
  final artifact = PlannedArtifact(
    name: context.assetName(ReleaseArch.arm64, 'apk'),
    arch: ReleaseArch.arm64,
  );
  return TargetPlan(
    steps: [
      Task(
        'copy $flutterApkName from $apkOutputPath '
        'into ${context.outputDirectory}',
        () async {
          File(
            context.path('$apkOutputPath/$flutterApkName'),
          ).copySync(context.outputPath(artifact.name));
        },
      ),
    ],
    artifacts: [artifact],
  );
}

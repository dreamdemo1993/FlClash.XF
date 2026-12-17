import 'dart:io';

import 'package:fl_clash/common/release_asset.dart';
import 'package:path/path.dart' as p;

import 'steps.dart';

class PackageContext {
  PackageContext({
    required this.root,
    required this.os,
    required this.arch,
    required this.version,
    required this.channel,
    required this.commit,
    required this.pubspecVersion,
    required this.description,
    required this.outputDirectory,
  });

  final String root;
  final ReleaseOs os;
  final ReleaseArch arch;
  final String version;
  final String channel;
  final String commit;

  /// `X.Y.Z+N`, which the installers and package managers record.
  final String pubspecVersion;
  final String description;
  final String outputDirectory;

  String get buildName => pubspecVersion.split('+').first;

  String get buildNumber => pubspecVersion.split('+').last;

  String path(String relative) => p.join(root, relative);

  String outputPath(String name) => p.join(outputDirectory, name);

  String stagingPath(String name) => p.join(outputDirectory, '.staging', name);

  String assetName(ReleaseArch arch, String extension, {ReleaseForm? form}) {
    return releaseAssetName(
      version: version,
      os: os,
      arch: arch,
      form: form,
      extension: extension,
    );
  }
}

class PlannedArtifact {
  const PlannedArtifact({required this.name, required this.arch, this.form});

  final String name;
  final ReleaseArch arch;
  final ReleaseForm? form;
}

class TargetPlan {
  const TargetPlan({required this.steps, required this.artifacts});

  final List<Step> steps;
  final List<PlannedArtifact> artifacts;
}

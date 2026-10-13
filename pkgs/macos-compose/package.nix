{
	lib,
	stdenvNoCC,
	stdlib,
	fetchFromGitHub,
	pythonHooks,
	python3Packages,
	poetry,
}: lib.callWith' python3Packages ({
	python,
	pytestCheckHook,
	pythonRelaxDepsHook,
	click,
	pyyaml,
	poetry-core,
}: let
	stdenv = stdenvNoCC;
in stdlib.makePackage stdenv (finalAttrs: let
	self = finalAttrs.finalPackage;
in {
	pname = "macos-compose";
	version = "1.2.1";

	outputs = [ "out" "dist" ];

	src = fetchFromGitHub {
		owner = "Granitosaurus";
		repo = "macos-compose";
		# One PR after the latest release of 1.2.1.
		# Committed on 2025-03-12.
		rev = "0bdd7b6cc0713103b6726834d79e2ad3f9fc7143";
		hash = "sha256-0ToUFciwiCSt/mIxgiugzIwkNOUHPhwmVtut2+1xitw=";
	};

	nativeBuildInputs = (pythonHooks python).asList ++ [
		pythonRelaxDepsHook
		poetry
		poetry-core
	];

	pypaBuildFlags = [
		# It's trying to find poetry-core==2.4.0 but we have 2.4.1.
		"--skip-dependency-check"
	];

	propagatedBuildInputs = [
		click
		pyyaml
	];

	pythonRelaxDeps = [ "click" "pyyaml" ];

	postFixup = "wrapPythonPrograms";

	nativeInstallCheckInputs = [
		pytestCheckHook
	];

	# We can't use versionCheckHook because macos-compose doesn't actually outputs its version.
	postInstallCheckHooks = [
		"$out/bin/gen-compose --help"
	];

	meta = {
		description = "Compose key for macOS";
		homepage = "https://github.com/Granitosaurus/macos-compose";
		license = with lib.licenses; [ gpl3Plus ];
		maintainers = with lib.maintainers; [ qyriad ];
		sourceProvenance = with lib.sourceTypes; [ fromSource ];
		platforms = lib.platforms.darwin;
		mainProgram = "gen-compose";
	};
}))

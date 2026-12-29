{
	lib,
	stdlib,
	stdenv,
	darwin,
	fetchFromGitHub,
	pkg-config,
	rustPlatform,
	rustHooks,
	cargo,
	installShellFiles,
	libusb1,
	udev,
	versionCheckHook,
}: lib.callWith [ darwin rustPlatform ] ({
	libiconv,
	DarwinTools,
	fetchCargoVendor,
}: let
	inherit (lib.mkPlatformPredicates stdenv.hostPlatform)
		optionalLinux
		optionalDarwin
	;
	inherit (stdenv) hostPlatform buildPlatform;
in stdlib.makePackage stdenv (finalAttrs: let
	self = finalAttrs.finalPackage;
in {
	pname = "cyme";
	version = "3.0.2";

	src = fetchFromGitHub {
		owner = "tuna-f1sh";
		repo = "cyme";
		tag = "v${self.version}";
		hash = "sha256-7+7OGG++UmUfSut/P5HWbim7dAw+dT9FxvNxkpBJciI=";
	};

	cargoDeps = fetchCargoVendor {
		name = lib.suffixName self "cargo-deps";
		inherit (self) src;
		hash = "sha256-nnZ0vquGARZ/JlUVBVPzPpwSBYdmZ2bjOMx6fQe1jis=";
	};
	cargoBuildFeatures = [
		"libusb"
		"udev"
		"udev_hwdb"
		"cli_generate"
	];

	nativeBuildInputs = rustHooks.asList ++ [
		cargo
		installShellFiles
		pkg-config
	] ++ optionalDarwin [
		DarwinTools
	];

	buildInputs = [
		libusb1
	] ++ optionalLinux [
		udev
	] ++ optionalDarwin [
		libiconv
	];

	checkFlags = [
		"--skip=integration_test"
		"--skip=test_run"
		"--skip=udev::hwdb::get"
	] ++ optionalDarwin [
		"--skip=test_device_filter"
		"--skip=test_tree"
		"--skip=test_list"
		"--skip=test_lsusb"
	];

	nativeInstallCheckInputs = [
		versionCheckHook
	];

	postInstall = lib.optionalDefault (buildPlatform.canExecute hostPlatform) ''
		"$out/bin/cyme" --gen
		installManPage ./doc/cyme.1

		installShellCompletion --cmd cyme --bash ./doc/cyme.bash
		installShellCompletion --cmd cyme --fish ./doc/cyme.fish
		installShellCompletion --cmd cyme --zsh ./doc/_cyme
		# TODO: where tf do powershell completions go

		install -Dm444 ./doc/cyme_example_config.json --target-directory "$out/share/cyme"
	'';

	meta = {
		homepage = "https://github.com/tuna-f1sh/cyme";
		description = "Modern cross-platform lsusb";
		longDescription = "List system USB buses and devices; a lib and modern cross-platform lsusb that attempts to maintain compatibility with, but also add new features";
		maintainers = with lib.maintainers; [ qyriad ];
		license = with lib.licenses; [ gpl3Plus ];
		sourceProvenance = with lib.sourceTypes; [ fromSource ];
		broken = lib.versionOlder cargo.version "1.88.0";
		# lol with doesn't shadow.
		#platforms = lib.platforms.darwin ++ (with lib.platforms; linux ++ windows);
		#platforms = lib.attrValues { inherit (lib.platforms) darwin linux windows; };
		mainProgram = "cyme";
	};
}))

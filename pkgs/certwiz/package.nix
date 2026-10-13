{
	lib,
	stdenv,
	stdlib,
	fetchFromGitHub,
	fetchGoModules,
	goHooks,
}: stdlib.makePackage stdenv (finalAttrs: let
	self = finalAttrs.finalPackage;
in {
	pname = "certwiz";
	version = "0.4.2";

	src = fetchFromGitHub {
		owner = "trahma";
		repo = "certwiz";
		tag = "v${self.version}";
		hash = "sha256-O4qT8M1oxbfmWNIjYqq6XhIdTPCKOGBZcON/BLdUJV4=";
	};

	goModules = fetchGoModules {
		name = lib.suffixName self "go-modules";
		inherit (self) src;
		hash = "sha256-fsMFctCxW6vcTx8LTSjEnioyRn+y4C3o0XGrTzGdbC8=";
	};

	nativeBuildInputs = goHooks.asList;

	meta = {
		homepage = "https://github.com/trahma/certwiz";
		description = "";
		maintainers = with lib.maintainers; [ qyriad ];
		license = with lib.licenses; [ ];
		sourceProvenance = with lib.sourceTypes; [ fromSource ];
		#platforms = lib.attrValues { inherit (lib.platforms) darwin linux windows; };
		mainProgram = "cert";
	};
})

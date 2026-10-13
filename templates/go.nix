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
	pname = "";
	version = "";

	src = fetchFromGitHub {
		owner = "";
		repo = "";
		tag = "";
		hash = lib.fakeHash;
	};

	goModules = fetchGoModules {
		name = lib.suffixName self "go-modules";
		inherit (self) src;
		hash = lib.fakeHash;
	};

	nativeBuildInputs = goHooks.asList;

	meta = {
		homepage = "";
		description = "";
		maintainers = with lib.maintainers; [ qyriad ];
		#license = with lib.licenses; [ ];
		sourceProvenance = with lib.sourceTypes; [ fromSource ];
		#platforms = lib.attrValues { inherit (lib.platforms) darwin linux windows; };
		#mainProgram = "";
	};
})

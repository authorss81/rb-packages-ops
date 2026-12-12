// web_html_escape - pure Redblue HTML5 escaping, unescaping and tag helpers.
//
// escape_html and escape_attr serialize untrusted text for element content and
// attribute values. unescape_html resolves HTML5 named and numeric character
// references in one pass. render_tag builds a small, safe element and
// strip_tags extracts visible text while discarding comments, declarations and
// raw script/style bodies.
//
// The named character reference table is the WHATWG HTML5 table as shipped in
// Python's html.entities (PSF-2.0). Every local carries a function-specific
// prefix because Redblue assignment reuses any live caller binding with the
// same name.
module web_html_escape
    constant WHE_ENTITY_GROUPS to [
        [
            ["AElig", "Æ"],
            ["AElig;", "Æ"],
            ["AMP", "&"],
            ["AMP;", "&"],
            ["Aacute", "Á"],
            ["Aacute;", "Á"],
            ["Abreve;", "Ă"],
            ["Acirc", "Â"],
            ["Acirc;", "Â"],
            ["Acy;", "А"],
            ["Afr;", "𝔄"],
            ["Agrave", "À"],
            ["Agrave;", "À"],
            ["Alpha;", "Α"],
            ["Amacr;", "Ā"],
            ["And;", "⩓"],
            ["Aogon;", "Ą"],
            ["Aopf;", "𝔸"],
            ["ApplyFunction;", "⁡"],
            ["Aring", "Å"],
            ["Aring;", "Å"],
            ["Ascr;", "𝒜"],
            ["Assign;", "≔"],
            ["Atilde", "Ã"],
            ["Atilde;", "Ã"],
            ["Auml", "Ä"],
            ["Auml;", "Ä"],
        ],
        [
            ["Backslash;", "∖"],
            ["Barv;", "⫧"],
            ["Barwed;", "⌆"],
            ["Bcy;", "Б"],
            ["Because;", "∵"],
            ["Bernoullis;", "ℬ"],
            ["Beta;", "Β"],
            ["Bfr;", "𝔅"],
            ["Bopf;", "𝔹"],
            ["Breve;", "˘"],
            ["Bscr;", "ℬ"],
            ["Bumpeq;", "≎"],
        ],
        [
            ["CHcy;", "Ч"],
            ["COPY", "©"],
            ["COPY;", "©"],
            ["Cacute;", "Ć"],
            ["Cap;", "⋒"],
            ["CapitalDifferentialD;", "ⅅ"],
            ["Cayleys;", "ℭ"],
            ["Ccaron;", "Č"],
            ["Ccedil", "Ç"],
            ["Ccedil;", "Ç"],
            ["Ccirc;", "Ĉ"],
            ["Cconint;", "∰"],
            ["Cdot;", "Ċ"],
            ["Cedilla;", "¸"],
            ["CenterDot;", "·"],
            ["Cfr;", "ℭ"],
            ["Chi;", "Χ"],
            ["CircleDot;", "⊙"],
            ["CircleMinus;", "⊖"],
            ["CirclePlus;", "⊕"],
            ["CircleTimes;", "⊗"],
            ["ClockwiseContourIntegral;", "∲"],
            ["CloseCurlyDoubleQuote;", "”"],
            ["CloseCurlyQuote;", "’"],
            ["Colon;", "∷"],
            ["Colone;", "⩴"],
            ["Congruent;", "≡"],
            ["Conint;", "∯"],
            ["ContourIntegral;", "∮"],
            ["Copf;", "ℂ"],
            ["Coproduct;", "∐"],
            ["CounterClockwiseContourIntegral;", "∳"],
            ["Cross;", "⨯"],
            ["Cscr;", "𝒞"],
            ["Cup;", "⋓"],
            ["CupCap;", "≍"],
        ],
        [
            ["DD;", "ⅅ"],
            ["DDotrahd;", "⤑"],
            ["DJcy;", "Ђ"],
            ["DScy;", "Ѕ"],
            ["DZcy;", "Џ"],
            ["Dagger;", "‡"],
            ["Darr;", "↡"],
            ["Dashv;", "⫤"],
            ["Dcaron;", "Ď"],
            ["Dcy;", "Д"],
            ["Del;", "∇"],
            ["Delta;", "Δ"],
            ["Dfr;", "𝔇"],
            ["DiacriticalAcute;", "´"],
            ["DiacriticalDot;", "˙"],
            ["DiacriticalDoubleAcute;", "˝"],
            ["DiacriticalGrave;", "`"],
            ["DiacriticalTilde;", "˜"],
            ["Diamond;", "⋄"],
            ["DifferentialD;", "ⅆ"],
            ["Dopf;", "𝔻"],
            ["Dot;", "¨"],
            ["DotDot;", "⃜"],
            ["DotEqual;", "≐"],
            ["DoubleContourIntegral;", "∯"],
            ["DoubleDot;", "¨"],
            ["DoubleDownArrow;", "⇓"],
            ["DoubleLeftArrow;", "⇐"],
            ["DoubleLeftRightArrow;", "⇔"],
            ["DoubleLeftTee;", "⫤"],
            ["DoubleLongLeftArrow;", "⟸"],
            ["DoubleLongLeftRightArrow;", "⟺"],
            ["DoubleLongRightArrow;", "⟹"],
            ["DoubleRightArrow;", "⇒"],
            ["DoubleRightTee;", "⊨"],
            ["DoubleUpArrow;", "⇑"],
            ["DoubleUpDownArrow;", "⇕"],
            ["DoubleVerticalBar;", "∥"],
            ["DownArrow;", "↓"],
            ["DownArrowBar;", "⤓"],
            ["DownArrowUpArrow;", "⇵"],
            ["DownBreve;", "̑"],
            ["DownLeftRightVector;", "⥐"],
            ["DownLeftTeeVector;", "⥞"],
            ["DownLeftVector;", "↽"],
            ["DownLeftVectorBar;", "⥖"],
            ["DownRightTeeVector;", "⥟"],
            ["DownRightVector;", "⇁"],
            ["DownRightVectorBar;", "⥗"],
            ["DownTee;", "⊤"],
            ["DownTeeArrow;", "↧"],
            ["Downarrow;", "⇓"],
            ["Dscr;", "𝒟"],
            ["Dstrok;", "Đ"],
        ],
        [
            ["ENG;", "Ŋ"],
            ["ETH", "Ð"],
            ["ETH;", "Ð"],
            ["Eacute", "É"],
            ["Eacute;", "É"],
            ["Ecaron;", "Ě"],
            ["Ecirc", "Ê"],
            ["Ecirc;", "Ê"],
            ["Ecy;", "Э"],
            ["Edot;", "Ė"],
            ["Efr;", "𝔈"],
            ["Egrave", "È"],
            ["Egrave;", "È"],
            ["Element;", "∈"],
            ["Emacr;", "Ē"],
            ["EmptySmallSquare;", "◻"],
            ["EmptyVerySmallSquare;", "▫"],
            ["Eogon;", "Ę"],
            ["Eopf;", "𝔼"],
            ["Epsilon;", "Ε"],
            ["Equal;", "⩵"],
            ["EqualTilde;", "≂"],
            ["Equilibrium;", "⇌"],
            ["Escr;", "ℰ"],
            ["Esim;", "⩳"],
            ["Eta;", "Η"],
            ["Euml", "Ë"],
            ["Euml;", "Ë"],
            ["Exists;", "∃"],
            ["ExponentialE;", "ⅇ"],
        ],
        [
            ["Fcy;", "Ф"],
            ["Ffr;", "𝔉"],
            ["FilledSmallSquare;", "◼"],
            ["FilledVerySmallSquare;", "▪"],
            ["Fopf;", "𝔽"],
            ["ForAll;", "∀"],
            ["Fouriertrf;", "ℱ"],
            ["Fscr;", "ℱ"],
        ],
        [
            ["GJcy;", "Ѓ"],
            ["GT", ">"],
            ["GT;", ">"],
            ["Gamma;", "Γ"],
            ["Gammad;", "Ϝ"],
            ["Gbreve;", "Ğ"],
            ["Gcedil;", "Ģ"],
            ["Gcirc;", "Ĝ"],
            ["Gcy;", "Г"],
            ["Gdot;", "Ġ"],
            ["Gfr;", "𝔊"],
            ["Gg;", "⋙"],
            ["Gopf;", "𝔾"],
            ["GreaterEqual;", "≥"],
            ["GreaterEqualLess;", "⋛"],
            ["GreaterFullEqual;", "≧"],
            ["GreaterGreater;", "⪢"],
            ["GreaterLess;", "≷"],
            ["GreaterSlantEqual;", "⩾"],
            ["GreaterTilde;", "≳"],
            ["Gscr;", "𝒢"],
            ["Gt;", "≫"],
        ],
        [
            ["HARDcy;", "Ъ"],
            ["Hacek;", "ˇ"],
            ["Hat;", "^"],
            ["Hcirc;", "Ĥ"],
            ["Hfr;", "ℌ"],
            ["HilbertSpace;", "ℋ"],
            ["Hopf;", "ℍ"],
            ["HorizontalLine;", "─"],
            ["Hscr;", "ℋ"],
            ["Hstrok;", "Ħ"],
            ["HumpDownHump;", "≎"],
            ["HumpEqual;", "≏"],
        ],
        [
            ["IEcy;", "Е"],
            ["IJlig;", "Ĳ"],
            ["IOcy;", "Ё"],
            ["Iacute", "Í"],
            ["Iacute;", "Í"],
            ["Icirc", "Î"],
            ["Icirc;", "Î"],
            ["Icy;", "И"],
            ["Idot;", "İ"],
            ["Ifr;", "ℑ"],
            ["Igrave", "Ì"],
            ["Igrave;", "Ì"],
            ["Im;", "ℑ"],
            ["Imacr;", "Ī"],
            ["ImaginaryI;", "ⅈ"],
            ["Implies;", "⇒"],
            ["Int;", "∬"],
            ["Integral;", "∫"],
            ["Intersection;", "⋂"],
            ["InvisibleComma;", "⁣"],
            ["InvisibleTimes;", "⁢"],
            ["Iogon;", "Į"],
            ["Iopf;", "𝕀"],
            ["Iota;", "Ι"],
            ["Iscr;", "ℐ"],
            ["Itilde;", "Ĩ"],
            ["Iukcy;", "І"],
            ["Iuml", "Ï"],
            ["Iuml;", "Ï"],
        ],
        [
            ["Jcirc;", "Ĵ"],
            ["Jcy;", "Й"],
            ["Jfr;", "𝔍"],
            ["Jopf;", "𝕁"],
            ["Jscr;", "𝒥"],
            ["Jsercy;", "Ј"],
            ["Jukcy;", "Є"],
        ],
        [
            ["KHcy;", "Х"],
            ["KJcy;", "Ќ"],
            ["Kappa;", "Κ"],
            ["Kcedil;", "Ķ"],
            ["Kcy;", "К"],
            ["Kfr;", "𝔎"],
            ["Kopf;", "𝕂"],
            ["Kscr;", "𝒦"],
        ],
        [
            ["LJcy;", "Љ"],
            ["LT", "<"],
            ["LT;", "<"],
            ["Lacute;", "Ĺ"],
            ["Lambda;", "Λ"],
            ["Lang;", "⟪"],
            ["Laplacetrf;", "ℒ"],
            ["Larr;", "↞"],
            ["Lcaron;", "Ľ"],
            ["Lcedil;", "Ļ"],
            ["Lcy;", "Л"],
            ["LeftAngleBracket;", "⟨"],
            ["LeftArrow;", "←"],
            ["LeftArrowBar;", "⇤"],
            ["LeftArrowRightArrow;", "⇆"],
            ["LeftCeiling;", "⌈"],
            ["LeftDoubleBracket;", "⟦"],
            ["LeftDownTeeVector;", "⥡"],
            ["LeftDownVector;", "⇃"],
            ["LeftDownVectorBar;", "⥙"],
            ["LeftFloor;", "⌊"],
            ["LeftRightArrow;", "↔"],
            ["LeftRightVector;", "⥎"],
            ["LeftTee;", "⊣"],
            ["LeftTeeArrow;", "↤"],
            ["LeftTeeVector;", "⥚"],
            ["LeftTriangle;", "⊲"],
            ["LeftTriangleBar;", "⧏"],
            ["LeftTriangleEqual;", "⊴"],
            ["LeftUpDownVector;", "⥑"],
            ["LeftUpTeeVector;", "⥠"],
            ["LeftUpVector;", "↿"],
            ["LeftUpVectorBar;", "⥘"],
            ["LeftVector;", "↼"],
            ["LeftVectorBar;", "⥒"],
            ["Leftarrow;", "⇐"],
            ["Leftrightarrow;", "⇔"],
            ["LessEqualGreater;", "⋚"],
            ["LessFullEqual;", "≦"],
            ["LessGreater;", "≶"],
            ["LessLess;", "⪡"],
            ["LessSlantEqual;", "⩽"],
            ["LessTilde;", "≲"],
            ["Lfr;", "𝔏"],
            ["Ll;", "⋘"],
            ["Lleftarrow;", "⇚"],
            ["Lmidot;", "Ŀ"],
            ["LongLeftArrow;", "⟵"],
            ["LongLeftRightArrow;", "⟷"],
            ["LongRightArrow;", "⟶"],
            ["Longleftarrow;", "⟸"],
            ["Longleftrightarrow;", "⟺"],
            ["Longrightarrow;", "⟹"],
            ["Lopf;", "𝕃"],
            ["LowerLeftArrow;", "↙"],
            ["LowerRightArrow;", "↘"],
            ["Lscr;", "ℒ"],
            ["Lsh;", "↰"],
            ["Lstrok;", "Ł"],
            ["Lt;", "≪"],
        ],
        [
            ["Map;", "⤅"],
            ["Mcy;", "М"],
            ["MediumSpace;", " "],
            ["Mellintrf;", "ℳ"],
            ["Mfr;", "𝔐"],
            ["MinusPlus;", "∓"],
            ["Mopf;", "𝕄"],
            ["Mscr;", "ℳ"],
            ["Mu;", "Μ"],
        ],
        [
            ["NJcy;", "Њ"],
            ["Nacute;", "Ń"],
            ["Ncaron;", "Ň"],
            ["Ncedil;", "Ņ"],
            ["Ncy;", "Н"],
            ["NegativeMediumSpace;", "​"],
            ["NegativeThickSpace;", "​"],
            ["NegativeThinSpace;", "​"],
            ["NegativeVeryThinSpace;", "​"],
            ["NestedGreaterGreater;", "≫"],
            ["NestedLessLess;", "≪"],
            ["NewLine;", "\n"],
            ["Nfr;", "𝔑"],
            ["NoBreak;", "⁠"],
            ["NonBreakingSpace;", " "],
            ["Nopf;", "ℕ"],
            ["Not;", "⫬"],
            ["NotCongruent;", "≢"],
            ["NotCupCap;", "≭"],
            ["NotDoubleVerticalBar;", "∦"],
            ["NotElement;", "∉"],
            ["NotEqual;", "≠"],
            ["NotEqualTilde;", "≂̸"],
            ["NotExists;", "∄"],
            ["NotGreater;", "≯"],
            ["NotGreaterEqual;", "≱"],
            ["NotGreaterFullEqual;", "≧̸"],
            ["NotGreaterGreater;", "≫̸"],
            ["NotGreaterLess;", "≹"],
            ["NotGreaterSlantEqual;", "⩾̸"],
            ["NotGreaterTilde;", "≵"],
            ["NotHumpDownHump;", "≎̸"],
            ["NotHumpEqual;", "≏̸"],
            ["NotLeftTriangle;", "⋪"],
            ["NotLeftTriangleBar;", "⧏̸"],
            ["NotLeftTriangleEqual;", "⋬"],
            ["NotLess;", "≮"],
            ["NotLessEqual;", "≰"],
            ["NotLessGreater;", "≸"],
            ["NotLessLess;", "≪̸"],
            ["NotLessSlantEqual;", "⩽̸"],
            ["NotLessTilde;", "≴"],
            ["NotNestedGreaterGreater;", "⪢̸"],
            ["NotNestedLessLess;", "⪡̸"],
            ["NotPrecedes;", "⊀"],
            ["NotPrecedesEqual;", "⪯̸"],
            ["NotPrecedesSlantEqual;", "⋠"],
            ["NotReverseElement;", "∌"],
            ["NotRightTriangle;", "⋫"],
            ["NotRightTriangleBar;", "⧐̸"],
            ["NotRightTriangleEqual;", "⋭"],
            ["NotSquareSubset;", "⊏̸"],
            ["NotSquareSubsetEqual;", "⋢"],
            ["NotSquareSuperset;", "⊐̸"],
            ["NotSquareSupersetEqual;", "⋣"],
            ["NotSubset;", "⊂⃒"],
            ["NotSubsetEqual;", "⊈"],
            ["NotSucceeds;", "⊁"],
            ["NotSucceedsEqual;", "⪰̸"],
            ["NotSucceedsSlantEqual;", "⋡"],
            ["NotSucceedsTilde;", "≿̸"],
            ["NotSuperset;", "⊃⃒"],
            ["NotSupersetEqual;", "⊉"],
            ["NotTilde;", "≁"],
            ["NotTildeEqual;", "≄"],
            ["NotTildeFullEqual;", "≇"],
            ["NotTildeTilde;", "≉"],
            ["NotVerticalBar;", "∤"],
            ["Nscr;", "𝒩"],
            ["Ntilde", "Ñ"],
            ["Ntilde;", "Ñ"],
            ["Nu;", "Ν"],
        ],
        [
            ["OElig;", "Œ"],
            ["Oacute", "Ó"],
            ["Oacute;", "Ó"],
            ["Ocirc", "Ô"],
            ["Ocirc;", "Ô"],
            ["Ocy;", "О"],
            ["Odblac;", "Ő"],
            ["Ofr;", "𝔒"],
            ["Ograve", "Ò"],
            ["Ograve;", "Ò"],
            ["Omacr;", "Ō"],
            ["Omega;", "Ω"],
            ["Omicron;", "Ο"],
            ["Oopf;", "𝕆"],
            ["OpenCurlyDoubleQuote;", "“"],
            ["OpenCurlyQuote;", "‘"],
            ["Or;", "⩔"],
            ["Oscr;", "𝒪"],
            ["Oslash", "Ø"],
            ["Oslash;", "Ø"],
            ["Otilde", "Õ"],
            ["Otilde;", "Õ"],
            ["Otimes;", "⨷"],
            ["Ouml", "Ö"],
            ["Ouml;", "Ö"],
            ["OverBar;", "‾"],
            ["OverBrace;", "⏞"],
            ["OverBracket;", "⎴"],
            ["OverParenthesis;", "⏜"],
        ],
        [
            ["PartialD;", "∂"],
            ["Pcy;", "П"],
            ["Pfr;", "𝔓"],
            ["Phi;", "Φ"],
            ["Pi;", "Π"],
            ["PlusMinus;", "±"],
            ["Poincareplane;", "ℌ"],
            ["Popf;", "ℙ"],
            ["Pr;", "⪻"],
            ["Precedes;", "≺"],
            ["PrecedesEqual;", "⪯"],
            ["PrecedesSlantEqual;", "≼"],
            ["PrecedesTilde;", "≾"],
            ["Prime;", "″"],
            ["Product;", "∏"],
            ["Proportion;", "∷"],
            ["Proportional;", "∝"],
            ["Pscr;", "𝒫"],
            ["Psi;", "Ψ"],
        ],
        [
            ["QUOT", "\""],
            ["QUOT;", "\""],
            ["Qfr;", "𝔔"],
            ["Qopf;", "ℚ"],
            ["Qscr;", "𝒬"],
        ],
        [
            ["RBarr;", "⤐"],
            ["REG", "®"],
            ["REG;", "®"],
            ["Racute;", "Ŕ"],
            ["Rang;", "⟫"],
            ["Rarr;", "↠"],
            ["Rarrtl;", "⤖"],
            ["Rcaron;", "Ř"],
            ["Rcedil;", "Ŗ"],
            ["Rcy;", "Р"],
            ["Re;", "ℜ"],
            ["ReverseElement;", "∋"],
            ["ReverseEquilibrium;", "⇋"],
            ["ReverseUpEquilibrium;", "⥯"],
            ["Rfr;", "ℜ"],
            ["Rho;", "Ρ"],
            ["RightAngleBracket;", "⟩"],
            ["RightArrow;", "→"],
            ["RightArrowBar;", "⇥"],
            ["RightArrowLeftArrow;", "⇄"],
            ["RightCeiling;", "⌉"],
            ["RightDoubleBracket;", "⟧"],
            ["RightDownTeeVector;", "⥝"],
            ["RightDownVector;", "⇂"],
            ["RightDownVectorBar;", "⥕"],
            ["RightFloor;", "⌋"],
            ["RightTee;", "⊢"],
            ["RightTeeArrow;", "↦"],
            ["RightTeeVector;", "⥛"],
            ["RightTriangle;", "⊳"],
            ["RightTriangleBar;", "⧐"],
            ["RightTriangleEqual;", "⊵"],
            ["RightUpDownVector;", "⥏"],
            ["RightUpTeeVector;", "⥜"],
            ["RightUpVector;", "↾"],
            ["RightUpVectorBar;", "⥔"],
            ["RightVector;", "⇀"],
            ["RightVectorBar;", "⥓"],
            ["Rightarrow;", "⇒"],
            ["Ropf;", "ℝ"],
            ["RoundImplies;", "⥰"],
            ["Rrightarrow;", "⇛"],
            ["Rscr;", "ℛ"],
            ["Rsh;", "↱"],
            ["RuleDelayed;", "⧴"],
        ],
        [
            ["SHCHcy;", "Щ"],
            ["SHcy;", "Ш"],
            ["SOFTcy;", "Ь"],
            ["Sacute;", "Ś"],
            ["Sc;", "⪼"],
            ["Scaron;", "Š"],
            ["Scedil;", "Ş"],
            ["Scirc;", "Ŝ"],
            ["Scy;", "С"],
            ["Sfr;", "𝔖"],
            ["ShortDownArrow;", "↓"],
            ["ShortLeftArrow;", "←"],
            ["ShortRightArrow;", "→"],
            ["ShortUpArrow;", "↑"],
            ["Sigma;", "Σ"],
            ["SmallCircle;", "∘"],
            ["Sopf;", "𝕊"],
            ["Sqrt;", "√"],
            ["Square;", "□"],
            ["SquareIntersection;", "⊓"],
            ["SquareSubset;", "⊏"],
            ["SquareSubsetEqual;", "⊑"],
            ["SquareSuperset;", "⊐"],
            ["SquareSupersetEqual;", "⊒"],
            ["SquareUnion;", "⊔"],
            ["Sscr;", "𝒮"],
            ["Star;", "⋆"],
            ["Sub;", "⋐"],
            ["Subset;", "⋐"],
            ["SubsetEqual;", "⊆"],
            ["Succeeds;", "≻"],
            ["SucceedsEqual;", "⪰"],
            ["SucceedsSlantEqual;", "≽"],
            ["SucceedsTilde;", "≿"],
            ["SuchThat;", "∋"],
            ["Sum;", "∑"],
            ["Sup;", "⋑"],
            ["Superset;", "⊃"],
            ["SupersetEqual;", "⊇"],
            ["Supset;", "⋑"],
        ],
        [
            ["THORN", "Þ"],
            ["THORN;", "Þ"],
            ["TRADE;", "™"],
            ["TSHcy;", "Ћ"],
            ["TScy;", "Ц"],
            ["Tab;", "\t"],
            ["Tau;", "Τ"],
            ["Tcaron;", "Ť"],
            ["Tcedil;", "Ţ"],
            ["Tcy;", "Т"],
            ["Tfr;", "𝔗"],
            ["Therefore;", "∴"],
            ["Theta;", "Θ"],
            ["ThickSpace;", "  "],
            ["ThinSpace;", " "],
            ["Tilde;", "∼"],
            ["TildeEqual;", "≃"],
            ["TildeFullEqual;", "≅"],
            ["TildeTilde;", "≈"],
            ["Topf;", "𝕋"],
            ["TripleDot;", "⃛"],
            ["Tscr;", "𝒯"],
            ["Tstrok;", "Ŧ"],
        ],
        [
            ["Uacute", "Ú"],
            ["Uacute;", "Ú"],
            ["Uarr;", "↟"],
            ["Uarrocir;", "⥉"],
            ["Ubrcy;", "Ў"],
            ["Ubreve;", "Ŭ"],
            ["Ucirc", "Û"],
            ["Ucirc;", "Û"],
            ["Ucy;", "У"],
            ["Udblac;", "Ű"],
            ["Ufr;", "𝔘"],
            ["Ugrave", "Ù"],
            ["Ugrave;", "Ù"],
            ["Umacr;", "Ū"],
            ["UnderBar;", "_"],
            ["UnderBrace;", "⏟"],
            ["UnderBracket;", "⎵"],
            ["UnderParenthesis;", "⏝"],
            ["Union;", "⋃"],
            ["UnionPlus;", "⊎"],
            ["Uogon;", "Ų"],
            ["Uopf;", "𝕌"],
            ["UpArrow;", "↑"],
            ["UpArrowBar;", "⤒"],
            ["UpArrowDownArrow;", "⇅"],
            ["UpDownArrow;", "↕"],
            ["UpEquilibrium;", "⥮"],
            ["UpTee;", "⊥"],
            ["UpTeeArrow;", "↥"],
            ["Uparrow;", "⇑"],
            ["Updownarrow;", "⇕"],
            ["UpperLeftArrow;", "↖"],
            ["UpperRightArrow;", "↗"],
            ["Upsi;", "ϒ"],
            ["Upsilon;", "Υ"],
            ["Uring;", "Ů"],
            ["Uscr;", "𝒰"],
            ["Utilde;", "Ũ"],
            ["Uuml", "Ü"],
            ["Uuml;", "Ü"],
        ],
        [
            ["VDash;", "⊫"],
            ["Vbar;", "⫫"],
            ["Vcy;", "В"],
            ["Vdash;", "⊩"],
            ["Vdashl;", "⫦"],
            ["Vee;", "⋁"],
            ["Verbar;", "‖"],
            ["Vert;", "‖"],
            ["VerticalBar;", "∣"],
            ["VerticalLine;", "|"],
            ["VerticalSeparator;", "❘"],
            ["VerticalTilde;", "≀"],
            ["VeryThinSpace;", " "],
            ["Vfr;", "𝔙"],
            ["Vopf;", "𝕍"],
            ["Vscr;", "𝒱"],
            ["Vvdash;", "⊪"],
        ],
        [
            ["Wcirc;", "Ŵ"],
            ["Wedge;", "⋀"],
            ["Wfr;", "𝔚"],
            ["Wopf;", "𝕎"],
            ["Wscr;", "𝒲"],
        ],
        [
            ["Xfr;", "𝔛"],
            ["Xi;", "Ξ"],
            ["Xopf;", "𝕏"],
            ["Xscr;", "𝒳"],
        ],
        [
            ["YAcy;", "Я"],
            ["YIcy;", "Ї"],
            ["YUcy;", "Ю"],
            ["Yacute", "Ý"],
            ["Yacute;", "Ý"],
            ["Ycirc;", "Ŷ"],
            ["Ycy;", "Ы"],
            ["Yfr;", "𝔜"],
            ["Yopf;", "𝕐"],
            ["Yscr;", "𝒴"],
            ["Yuml;", "Ÿ"],
        ],
        [
            ["ZHcy;", "Ж"],
            ["Zacute;", "Ź"],
            ["Zcaron;", "Ž"],
            ["Zcy;", "З"],
            ["Zdot;", "Ż"],
            ["ZeroWidthSpace;", "​"],
            ["Zeta;", "Ζ"],
            ["Zfr;", "ℨ"],
            ["Zopf;", "ℤ"],
            ["Zscr;", "𝒵"],
        ],
        [
            ["aacute", "á"],
            ["aacute;", "á"],
            ["abreve;", "ă"],
            ["ac;", "∾"],
            ["acE;", "∾̳"],
            ["acd;", "∿"],
            ["acirc", "â"],
            ["acirc;", "â"],
            ["acute", "´"],
            ["acute;", "´"],
            ["acy;", "а"],
            ["aelig", "æ"],
            ["aelig;", "æ"],
            ["af;", "⁡"],
            ["afr;", "𝔞"],
            ["agrave", "à"],
            ["agrave;", "à"],
            ["alefsym;", "ℵ"],
            ["aleph;", "ℵ"],
            ["alpha;", "α"],
            ["amacr;", "ā"],
            ["amalg;", "⨿"],
            ["amp", "&"],
            ["amp;", "&"],
            ["and;", "∧"],
            ["andand;", "⩕"],
            ["andd;", "⩜"],
            ["andslope;", "⩘"],
            ["andv;", "⩚"],
            ["ang;", "∠"],
            ["ange;", "⦤"],
            ["angle;", "∠"],
            ["angmsd;", "∡"],
            ["angmsdaa;", "⦨"],
            ["angmsdab;", "⦩"],
            ["angmsdac;", "⦪"],
            ["angmsdad;", "⦫"],
            ["angmsdae;", "⦬"],
            ["angmsdaf;", "⦭"],
            ["angmsdag;", "⦮"],
            ["angmsdah;", "⦯"],
            ["angrt;", "∟"],
            ["angrtvb;", "⊾"],
            ["angrtvbd;", "⦝"],
            ["angsph;", "∢"],
            ["angst;", "Å"],
            ["angzarr;", "⍼"],
            ["aogon;", "ą"],
            ["aopf;", "𝕒"],
            ["ap;", "≈"],
            ["apE;", "⩰"],
            ["apacir;", "⩯"],
            ["ape;", "≊"],
            ["apid;", "≋"],
            ["apos;", "'"],
            ["approx;", "≈"],
            ["approxeq;", "≊"],
            ["aring", "å"],
            ["aring;", "å"],
            ["ascr;", "𝒶"],
            ["ast;", "*"],
            ["asymp;", "≈"],
            ["asympeq;", "≍"],
            ["atilde", "ã"],
            ["atilde;", "ã"],
            ["auml", "ä"],
            ["auml;", "ä"],
            ["awconint;", "∳"],
            ["awint;", "⨑"],
        ],
        [
            ["bNot;", "⫭"],
            ["backcong;", "≌"],
            ["backepsilon;", "϶"],
            ["backprime;", "‵"],
            ["backsim;", "∽"],
            ["backsimeq;", "⋍"],
            ["barvee;", "⊽"],
            ["barwed;", "⌅"],
            ["barwedge;", "⌅"],
            ["bbrk;", "⎵"],
            ["bbrktbrk;", "⎶"],
            ["bcong;", "≌"],
            ["bcy;", "б"],
            ["bdquo;", "„"],
            ["becaus;", "∵"],
            ["because;", "∵"],
            ["bemptyv;", "⦰"],
            ["bepsi;", "϶"],
            ["bernou;", "ℬ"],
            ["beta;", "β"],
            ["beth;", "ℶ"],
            ["between;", "≬"],
            ["bfr;", "𝔟"],
            ["bigcap;", "⋂"],
            ["bigcirc;", "◯"],
            ["bigcup;", "⋃"],
            ["bigodot;", "⨀"],
            ["bigoplus;", "⨁"],
            ["bigotimes;", "⨂"],
            ["bigsqcup;", "⨆"],
            ["bigstar;", "★"],
            ["bigtriangledown;", "▽"],
            ["bigtriangleup;", "△"],
            ["biguplus;", "⨄"],
            ["bigvee;", "⋁"],
            ["bigwedge;", "⋀"],
            ["bkarow;", "⤍"],
            ["blacklozenge;", "⧫"],
            ["blacksquare;", "▪"],
            ["blacktriangle;", "▴"],
            ["blacktriangledown;", "▾"],
            ["blacktriangleleft;", "◂"],
            ["blacktriangleright;", "▸"],
            ["blank;", "␣"],
            ["blk12;", "▒"],
            ["blk14;", "░"],
            ["blk34;", "▓"],
            ["block;", "█"],
            ["bne;", "=⃥"],
            ["bnequiv;", "≡⃥"],
            ["bnot;", "⌐"],
            ["bopf;", "𝕓"],
            ["bot;", "⊥"],
            ["bottom;", "⊥"],
            ["bowtie;", "⋈"],
            ["boxDL;", "╗"],
            ["boxDR;", "╔"],
            ["boxDl;", "╖"],
            ["boxDr;", "╓"],
            ["boxH;", "═"],
            ["boxHD;", "╦"],
            ["boxHU;", "╩"],
            ["boxHd;", "╤"],
            ["boxHu;", "╧"],
            ["boxUL;", "╝"],
            ["boxUR;", "╚"],
            ["boxUl;", "╜"],
            ["boxUr;", "╙"],
            ["boxV;", "║"],
            ["boxVH;", "╬"],
            ["boxVL;", "╣"],
            ["boxVR;", "╠"],
            ["boxVh;", "╫"],
            ["boxVl;", "╢"],
            ["boxVr;", "╟"],
            ["boxbox;", "⧉"],
            ["boxdL;", "╕"],
            ["boxdR;", "╒"],
            ["boxdl;", "┐"],
            ["boxdr;", "┌"],
            ["boxh;", "─"],
            ["boxhD;", "╥"],
            ["boxhU;", "╨"],
            ["boxhd;", "┬"],
            ["boxhu;", "┴"],
            ["boxminus;", "⊟"],
            ["boxplus;", "⊞"],
            ["boxtimes;", "⊠"],
            ["boxuL;", "╛"],
            ["boxuR;", "╘"],
            ["boxul;", "┘"],
            ["boxur;", "└"],
            ["boxv;", "│"],
            ["boxvH;", "╪"],
            ["boxvL;", "╡"],
            ["boxvR;", "╞"],
            ["boxvh;", "┼"],
            ["boxvl;", "┤"],
            ["boxvr;", "├"],
            ["bprime;", "‵"],
            ["breve;", "˘"],
            ["brvbar", "¦"],
            ["brvbar;", "¦"],
            ["bscr;", "𝒷"],
            ["bsemi;", "⁏"],
            ["bsim;", "∽"],
            ["bsime;", "⋍"],
            ["bsol;", "\\"],
            ["bsolb;", "⧅"],
            ["bsolhsub;", "⟈"],
            ["bull;", "•"],
            ["bullet;", "•"],
            ["bump;", "≎"],
            ["bumpE;", "⪮"],
            ["bumpe;", "≏"],
            ["bumpeq;", "≏"],
        ],
        [
            ["cacute;", "ć"],
            ["cap;", "∩"],
            ["capand;", "⩄"],
            ["capbrcup;", "⩉"],
            ["capcap;", "⩋"],
            ["capcup;", "⩇"],
            ["capdot;", "⩀"],
            ["caps;", "∩︀"],
            ["caret;", "⁁"],
            ["caron;", "ˇ"],
            ["ccaps;", "⩍"],
            ["ccaron;", "č"],
            ["ccedil", "ç"],
            ["ccedil;", "ç"],
            ["ccirc;", "ĉ"],
            ["ccups;", "⩌"],
            ["ccupssm;", "⩐"],
            ["cdot;", "ċ"],
            ["cedil", "¸"],
            ["cedil;", "¸"],
            ["cemptyv;", "⦲"],
            ["cent", "¢"],
            ["cent;", "¢"],
            ["centerdot;", "·"],
            ["cfr;", "𝔠"],
            ["chcy;", "ч"],
            ["check;", "✓"],
            ["checkmark;", "✓"],
            ["chi;", "χ"],
            ["cir;", "○"],
            ["cirE;", "⧃"],
            ["circ;", "ˆ"],
            ["circeq;", "≗"],
            ["circlearrowleft;", "↺"],
            ["circlearrowright;", "↻"],
            ["circledR;", "®"],
            ["circledS;", "Ⓢ"],
            ["circledast;", "⊛"],
            ["circledcirc;", "⊚"],
            ["circleddash;", "⊝"],
            ["cire;", "≗"],
            ["cirfnint;", "⨐"],
            ["cirmid;", "⫯"],
            ["cirscir;", "⧂"],
            ["clubs;", "♣"],
            ["clubsuit;", "♣"],
            ["colon;", ":"],
            ["colone;", "≔"],
            ["coloneq;", "≔"],
            ["comma;", ","],
            ["commat;", "@"],
            ["comp;", "∁"],
            ["compfn;", "∘"],
            ["complement;", "∁"],
            ["complexes;", "ℂ"],
            ["cong;", "≅"],
            ["congdot;", "⩭"],
            ["conint;", "∮"],
            ["copf;", "𝕔"],
            ["coprod;", "∐"],
            ["copy", "©"],
            ["copy;", "©"],
            ["copysr;", "℗"],
            ["crarr;", "↵"],
            ["cross;", "✗"],
            ["cscr;", "𝒸"],
            ["csub;", "⫏"],
            ["csube;", "⫑"],
            ["csup;", "⫐"],
            ["csupe;", "⫒"],
            ["ctdot;", "⋯"],
            ["cudarrl;", "⤸"],
            ["cudarrr;", "⤵"],
            ["cuepr;", "⋞"],
            ["cuesc;", "⋟"],
            ["cularr;", "↶"],
            ["cularrp;", "⤽"],
            ["cup;", "∪"],
            ["cupbrcap;", "⩈"],
            ["cupcap;", "⩆"],
            ["cupcup;", "⩊"],
            ["cupdot;", "⊍"],
            ["cupor;", "⩅"],
            ["cups;", "∪︀"],
            ["curarr;", "↷"],
            ["curarrm;", "⤼"],
            ["curlyeqprec;", "⋞"],
            ["curlyeqsucc;", "⋟"],
            ["curlyvee;", "⋎"],
            ["curlywedge;", "⋏"],
            ["curren", "¤"],
            ["curren;", "¤"],
            ["curvearrowleft;", "↶"],
            ["curvearrowright;", "↷"],
            ["cuvee;", "⋎"],
            ["cuwed;", "⋏"],
            ["cwconint;", "∲"],
            ["cwint;", "∱"],
            ["cylcty;", "⌭"],
        ],
        [
            ["dArr;", "⇓"],
            ["dHar;", "⥥"],
            ["dagger;", "†"],
            ["daleth;", "ℸ"],
            ["darr;", "↓"],
            ["dash;", "‐"],
            ["dashv;", "⊣"],
            ["dbkarow;", "⤏"],
            ["dblac;", "˝"],
            ["dcaron;", "ď"],
            ["dcy;", "д"],
            ["dd;", "ⅆ"],
            ["ddagger;", "‡"],
            ["ddarr;", "⇊"],
            ["ddotseq;", "⩷"],
            ["deg", "°"],
            ["deg;", "°"],
            ["delta;", "δ"],
            ["demptyv;", "⦱"],
            ["dfisht;", "⥿"],
            ["dfr;", "𝔡"],
            ["dharl;", "⇃"],
            ["dharr;", "⇂"],
            ["diam;", "⋄"],
            ["diamond;", "⋄"],
            ["diamondsuit;", "♦"],
            ["diams;", "♦"],
            ["die;", "¨"],
            ["digamma;", "ϝ"],
            ["disin;", "⋲"],
            ["div;", "÷"],
            ["divide", "÷"],
            ["divide;", "÷"],
            ["divideontimes;", "⋇"],
            ["divonx;", "⋇"],
            ["djcy;", "ђ"],
            ["dlcorn;", "⌞"],
            ["dlcrop;", "⌍"],
            ["dollar;", "$"],
            ["dopf;", "𝕕"],
            ["dot;", "˙"],
            ["doteq;", "≐"],
            ["doteqdot;", "≑"],
            ["dotminus;", "∸"],
            ["dotplus;", "∔"],
            ["dotsquare;", "⊡"],
            ["doublebarwedge;", "⌆"],
            ["downarrow;", "↓"],
            ["downdownarrows;", "⇊"],
            ["downharpoonleft;", "⇃"],
            ["downharpoonright;", "⇂"],
            ["drbkarow;", "⤐"],
            ["drcorn;", "⌟"],
            ["drcrop;", "⌌"],
            ["dscr;", "𝒹"],
            ["dscy;", "ѕ"],
            ["dsol;", "⧶"],
            ["dstrok;", "đ"],
            ["dtdot;", "⋱"],
            ["dtri;", "▿"],
            ["dtrif;", "▾"],
            ["duarr;", "⇵"],
            ["duhar;", "⥯"],
            ["dwangle;", "⦦"],
            ["dzcy;", "џ"],
            ["dzigrarr;", "⟿"],
        ],
        [
            ["eDDot;", "⩷"],
            ["eDot;", "≑"],
            ["eacute", "é"],
            ["eacute;", "é"],
            ["easter;", "⩮"],
            ["ecaron;", "ě"],
            ["ecir;", "≖"],
            ["ecirc", "ê"],
            ["ecirc;", "ê"],
            ["ecolon;", "≕"],
            ["ecy;", "э"],
            ["edot;", "ė"],
            ["ee;", "ⅇ"],
            ["efDot;", "≒"],
            ["efr;", "𝔢"],
            ["eg;", "⪚"],
            ["egrave", "è"],
            ["egrave;", "è"],
            ["egs;", "⪖"],
            ["egsdot;", "⪘"],
            ["el;", "⪙"],
            ["elinters;", "⏧"],
            ["ell;", "ℓ"],
            ["els;", "⪕"],
            ["elsdot;", "⪗"],
            ["emacr;", "ē"],
            ["empty;", "∅"],
            ["emptyset;", "∅"],
            ["emptyv;", "∅"],
            ["emsp13;", " "],
            ["emsp14;", " "],
            ["emsp;", " "],
            ["eng;", "ŋ"],
            ["ensp;", " "],
            ["eogon;", "ę"],
            ["eopf;", "𝕖"],
            ["epar;", "⋕"],
            ["eparsl;", "⧣"],
            ["eplus;", "⩱"],
            ["epsi;", "ε"],
            ["epsilon;", "ε"],
            ["epsiv;", "ϵ"],
            ["eqcirc;", "≖"],
            ["eqcolon;", "≕"],
            ["eqsim;", "≂"],
            ["eqslantgtr;", "⪖"],
            ["eqslantless;", "⪕"],
            ["equals;", "="],
            ["equest;", "≟"],
            ["equiv;", "≡"],
            ["equivDD;", "⩸"],
            ["eqvparsl;", "⧥"],
            ["erDot;", "≓"],
            ["erarr;", "⥱"],
            ["escr;", "ℯ"],
            ["esdot;", "≐"],
            ["esim;", "≂"],
            ["eta;", "η"],
            ["eth", "ð"],
            ["eth;", "ð"],
            ["euml", "ë"],
            ["euml;", "ë"],
            ["euro;", "€"],
            ["excl;", "!"],
            ["exist;", "∃"],
            ["expectation;", "ℰ"],
            ["exponentiale;", "ⅇ"],
        ],
        [
            ["fallingdotseq;", "≒"],
            ["fcy;", "ф"],
            ["female;", "♀"],
            ["ffilig;", "ﬃ"],
            ["fflig;", "ﬀ"],
            ["ffllig;", "ﬄ"],
            ["ffr;", "𝔣"],
            ["filig;", "ﬁ"],
            ["fjlig;", "fj"],
            ["flat;", "♭"],
            ["fllig;", "ﬂ"],
            ["fltns;", "▱"],
            ["fnof;", "ƒ"],
            ["fopf;", "𝕗"],
            ["forall;", "∀"],
            ["fork;", "⋔"],
            ["forkv;", "⫙"],
            ["fpartint;", "⨍"],
            ["frac12", "½"],
            ["frac12;", "½"],
            ["frac13;", "⅓"],
            ["frac14", "¼"],
            ["frac14;", "¼"],
            ["frac15;", "⅕"],
            ["frac16;", "⅙"],
            ["frac18;", "⅛"],
            ["frac23;", "⅔"],
            ["frac25;", "⅖"],
            ["frac34", "¾"],
            ["frac34;", "¾"],
            ["frac35;", "⅗"],
            ["frac38;", "⅜"],
            ["frac45;", "⅘"],
            ["frac56;", "⅚"],
            ["frac58;", "⅝"],
            ["frac78;", "⅞"],
            ["frasl;", "⁄"],
            ["frown;", "⌢"],
            ["fscr;", "𝒻"],
        ],
        [
            ["gE;", "≧"],
            ["gEl;", "⪌"],
            ["gacute;", "ǵ"],
            ["gamma;", "γ"],
            ["gammad;", "ϝ"],
            ["gap;", "⪆"],
            ["gbreve;", "ğ"],
            ["gcirc;", "ĝ"],
            ["gcy;", "г"],
            ["gdot;", "ġ"],
            ["ge;", "≥"],
            ["gel;", "⋛"],
            ["geq;", "≥"],
            ["geqq;", "≧"],
            ["geqslant;", "⩾"],
            ["ges;", "⩾"],
            ["gescc;", "⪩"],
            ["gesdot;", "⪀"],
            ["gesdoto;", "⪂"],
            ["gesdotol;", "⪄"],
            ["gesl;", "⋛︀"],
            ["gesles;", "⪔"],
            ["gfr;", "𝔤"],
            ["gg;", "≫"],
            ["ggg;", "⋙"],
            ["gimel;", "ℷ"],
            ["gjcy;", "ѓ"],
            ["gl;", "≷"],
            ["glE;", "⪒"],
            ["gla;", "⪥"],
            ["glj;", "⪤"],
            ["gnE;", "≩"],
            ["gnap;", "⪊"],
            ["gnapprox;", "⪊"],
            ["gne;", "⪈"],
            ["gneq;", "⪈"],
            ["gneqq;", "≩"],
            ["gnsim;", "⋧"],
            ["gopf;", "𝕘"],
            ["grave;", "`"],
            ["gscr;", "ℊ"],
            ["gsim;", "≳"],
            ["gsime;", "⪎"],
            ["gsiml;", "⪐"],
            ["gt", ">"],
            ["gt;", ">"],
            ["gtcc;", "⪧"],
            ["gtcir;", "⩺"],
            ["gtdot;", "⋗"],
            ["gtlPar;", "⦕"],
            ["gtquest;", "⩼"],
            ["gtrapprox;", "⪆"],
            ["gtrarr;", "⥸"],
            ["gtrdot;", "⋗"],
            ["gtreqless;", "⋛"],
            ["gtreqqless;", "⪌"],
            ["gtrless;", "≷"],
            ["gtrsim;", "≳"],
            ["gvertneqq;", "≩︀"],
            ["gvnE;", "≩︀"],
        ],
        [
            ["hArr;", "⇔"],
            ["hairsp;", " "],
            ["half;", "½"],
            ["hamilt;", "ℋ"],
            ["hardcy;", "ъ"],
            ["harr;", "↔"],
            ["harrcir;", "⥈"],
            ["harrw;", "↭"],
            ["hbar;", "ℏ"],
            ["hcirc;", "ĥ"],
            ["hearts;", "♥"],
            ["heartsuit;", "♥"],
            ["hellip;", "…"],
            ["hercon;", "⊹"],
            ["hfr;", "𝔥"],
            ["hksearow;", "⤥"],
            ["hkswarow;", "⤦"],
            ["hoarr;", "⇿"],
            ["homtht;", "∻"],
            ["hookleftarrow;", "↩"],
            ["hookrightarrow;", "↪"],
            ["hopf;", "𝕙"],
            ["horbar;", "―"],
            ["hscr;", "𝒽"],
            ["hslash;", "ℏ"],
            ["hstrok;", "ħ"],
            ["hybull;", "⁃"],
            ["hyphen;", "‐"],
        ],
        [
            ["iacute", "í"],
            ["iacute;", "í"],
            ["ic;", "⁣"],
            ["icirc", "î"],
            ["icirc;", "î"],
            ["icy;", "и"],
            ["iecy;", "е"],
            ["iexcl", "¡"],
            ["iexcl;", "¡"],
            ["iff;", "⇔"],
            ["ifr;", "𝔦"],
            ["igrave", "ì"],
            ["igrave;", "ì"],
            ["ii;", "ⅈ"],
            ["iiiint;", "⨌"],
            ["iiint;", "∭"],
            ["iinfin;", "⧜"],
            ["iiota;", "℩"],
            ["ijlig;", "ĳ"],
            ["imacr;", "ī"],
            ["image;", "ℑ"],
            ["imagline;", "ℐ"],
            ["imagpart;", "ℑ"],
            ["imath;", "ı"],
            ["imof;", "⊷"],
            ["imped;", "Ƶ"],
            ["in;", "∈"],
            ["incare;", "℅"],
            ["infin;", "∞"],
            ["infintie;", "⧝"],
            ["inodot;", "ı"],
            ["int;", "∫"],
            ["intcal;", "⊺"],
            ["integers;", "ℤ"],
            ["intercal;", "⊺"],
            ["intlarhk;", "⨗"],
            ["intprod;", "⨼"],
            ["iocy;", "ё"],
            ["iogon;", "į"],
            ["iopf;", "𝕚"],
            ["iota;", "ι"],
            ["iprod;", "⨼"],
            ["iquest", "¿"],
            ["iquest;", "¿"],
            ["iscr;", "𝒾"],
            ["isin;", "∈"],
            ["isinE;", "⋹"],
            ["isindot;", "⋵"],
            ["isins;", "⋴"],
            ["isinsv;", "⋳"],
            ["isinv;", "∈"],
            ["it;", "⁢"],
            ["itilde;", "ĩ"],
            ["iukcy;", "і"],
            ["iuml", "ï"],
            ["iuml;", "ï"],
        ],
        [
            ["jcirc;", "ĵ"],
            ["jcy;", "й"],
            ["jfr;", "𝔧"],
            ["jmath;", "ȷ"],
            ["jopf;", "𝕛"],
            ["jscr;", "𝒿"],
            ["jsercy;", "ј"],
            ["jukcy;", "є"],
        ],
        [
            ["kappa;", "κ"],
            ["kappav;", "ϰ"],
            ["kcedil;", "ķ"],
            ["kcy;", "к"],
            ["kfr;", "𝔨"],
            ["kgreen;", "ĸ"],
            ["khcy;", "х"],
            ["kjcy;", "ќ"],
            ["kopf;", "𝕜"],
            ["kscr;", "𝓀"],
        ],
        [
            ["lAarr;", "⇚"],
            ["lArr;", "⇐"],
            ["lAtail;", "⤛"],
            ["lBarr;", "⤎"],
            ["lE;", "≦"],
            ["lEg;", "⪋"],
            ["lHar;", "⥢"],
            ["lacute;", "ĺ"],
            ["laemptyv;", "⦴"],
            ["lagran;", "ℒ"],
            ["lambda;", "λ"],
            ["lang;", "⟨"],
            ["langd;", "⦑"],
            ["langle;", "⟨"],
            ["lap;", "⪅"],
            ["laquo", "«"],
            ["laquo;", "«"],
            ["larr;", "←"],
            ["larrb;", "⇤"],
            ["larrbfs;", "⤟"],
            ["larrfs;", "⤝"],
            ["larrhk;", "↩"],
            ["larrlp;", "↫"],
            ["larrpl;", "⤹"],
            ["larrsim;", "⥳"],
            ["larrtl;", "↢"],
            ["lat;", "⪫"],
            ["latail;", "⤙"],
            ["late;", "⪭"],
            ["lates;", "⪭︀"],
            ["lbarr;", "⤌"],
            ["lbbrk;", "❲"],
            ["lbrace;", "{"],
            ["lbrack;", "["],
            ["lbrke;", "⦋"],
            ["lbrksld;", "⦏"],
            ["lbrkslu;", "⦍"],
            ["lcaron;", "ľ"],
            ["lcedil;", "ļ"],
            ["lceil;", "⌈"],
            ["lcub;", "{"],
            ["lcy;", "л"],
            ["ldca;", "⤶"],
            ["ldquo;", "“"],
            ["ldquor;", "„"],
            ["ldrdhar;", "⥧"],
            ["ldrushar;", "⥋"],
            ["ldsh;", "↲"],
            ["le;", "≤"],
            ["leftarrow;", "←"],
            ["leftarrowtail;", "↢"],
            ["leftharpoondown;", "↽"],
            ["leftharpoonup;", "↼"],
            ["leftleftarrows;", "⇇"],
            ["leftrightarrow;", "↔"],
            ["leftrightarrows;", "⇆"],
            ["leftrightharpoons;", "⇋"],
            ["leftrightsquigarrow;", "↭"],
            ["leftthreetimes;", "⋋"],
            ["leg;", "⋚"],
            ["leq;", "≤"],
            ["leqq;", "≦"],
            ["leqslant;", "⩽"],
            ["les;", "⩽"],
            ["lescc;", "⪨"],
            ["lesdot;", "⩿"],
            ["lesdoto;", "⪁"],
            ["lesdotor;", "⪃"],
            ["lesg;", "⋚︀"],
            ["lesges;", "⪓"],
            ["lessapprox;", "⪅"],
            ["lessdot;", "⋖"],
            ["lesseqgtr;", "⋚"],
            ["lesseqqgtr;", "⪋"],
            ["lessgtr;", "≶"],
            ["lesssim;", "≲"],
            ["lfisht;", "⥼"],
            ["lfloor;", "⌊"],
            ["lfr;", "𝔩"],
            ["lg;", "≶"],
            ["lgE;", "⪑"],
            ["lhard;", "↽"],
            ["lharu;", "↼"],
            ["lharul;", "⥪"],
            ["lhblk;", "▄"],
            ["ljcy;", "љ"],
            ["ll;", "≪"],
            ["llarr;", "⇇"],
            ["llcorner;", "⌞"],
            ["llhard;", "⥫"],
            ["lltri;", "◺"],
            ["lmidot;", "ŀ"],
            ["lmoust;", "⎰"],
            ["lmoustache;", "⎰"],
            ["lnE;", "≨"],
            ["lnap;", "⪉"],
            ["lnapprox;", "⪉"],
            ["lne;", "⪇"],
            ["lneq;", "⪇"],
            ["lneqq;", "≨"],
            ["lnsim;", "⋦"],
            ["loang;", "⟬"],
            ["loarr;", "⇽"],
            ["lobrk;", "⟦"],
            ["longleftarrow;", "⟵"],
            ["longleftrightarrow;", "⟷"],
            ["longmapsto;", "⟼"],
            ["longrightarrow;", "⟶"],
            ["looparrowleft;", "↫"],
            ["looparrowright;", "↬"],
            ["lopar;", "⦅"],
            ["lopf;", "𝕝"],
            ["loplus;", "⨭"],
            ["lotimes;", "⨴"],
            ["lowast;", "∗"],
            ["lowbar;", "_"],
            ["loz;", "◊"],
            ["lozenge;", "◊"],
            ["lozf;", "⧫"],
            ["lpar;", "("],
            ["lparlt;", "⦓"],
            ["lrarr;", "⇆"],
            ["lrcorner;", "⌟"],
            ["lrhar;", "⇋"],
            ["lrhard;", "⥭"],
            ["lrm;", "‎"],
            ["lrtri;", "⊿"],
            ["lsaquo;", "‹"],
            ["lscr;", "𝓁"],
            ["lsh;", "↰"],
            ["lsim;", "≲"],
            ["lsime;", "⪍"],
            ["lsimg;", "⪏"],
            ["lsqb;", "["],
            ["lsquo;", "‘"],
            ["lsquor;", "‚"],
            ["lstrok;", "ł"],
            ["lt", "<"],
            ["lt;", "<"],
            ["ltcc;", "⪦"],
            ["ltcir;", "⩹"],
            ["ltdot;", "⋖"],
            ["lthree;", "⋋"],
            ["ltimes;", "⋉"],
            ["ltlarr;", "⥶"],
            ["ltquest;", "⩻"],
            ["ltrPar;", "⦖"],
            ["ltri;", "◃"],
            ["ltrie;", "⊴"],
            ["ltrif;", "◂"],
            ["lurdshar;", "⥊"],
            ["luruhar;", "⥦"],
            ["lvertneqq;", "≨︀"],
            ["lvnE;", "≨︀"],
        ],
        [
            ["mDDot;", "∺"],
            ["macr", "¯"],
            ["macr;", "¯"],
            ["male;", "♂"],
            ["malt;", "✠"],
            ["maltese;", "✠"],
            ["map;", "↦"],
            ["mapsto;", "↦"],
            ["mapstodown;", "↧"],
            ["mapstoleft;", "↤"],
            ["mapstoup;", "↥"],
            ["marker;", "▮"],
            ["mcomma;", "⨩"],
            ["mcy;", "м"],
            ["mdash;", "—"],
            ["measuredangle;", "∡"],
            ["mfr;", "𝔪"],
            ["mho;", "℧"],
            ["micro", "µ"],
            ["micro;", "µ"],
            ["mid;", "∣"],
            ["midast;", "*"],
            ["midcir;", "⫰"],
            ["middot", "·"],
            ["middot;", "·"],
            ["minus;", "−"],
            ["minusb;", "⊟"],
            ["minusd;", "∸"],
            ["minusdu;", "⨪"],
            ["mlcp;", "⫛"],
            ["mldr;", "…"],
            ["mnplus;", "∓"],
            ["models;", "⊧"],
            ["mopf;", "𝕞"],
            ["mp;", "∓"],
            ["mscr;", "𝓂"],
            ["mstpos;", "∾"],
            ["mu;", "μ"],
            ["multimap;", "⊸"],
            ["mumap;", "⊸"],
        ],
        [
            ["nGg;", "⋙̸"],
            ["nGt;", "≫⃒"],
            ["nGtv;", "≫̸"],
            ["nLeftarrow;", "⇍"],
            ["nLeftrightarrow;", "⇎"],
            ["nLl;", "⋘̸"],
            ["nLt;", "≪⃒"],
            ["nLtv;", "≪̸"],
            ["nRightarrow;", "⇏"],
            ["nVDash;", "⊯"],
            ["nVdash;", "⊮"],
            ["nabla;", "∇"],
            ["nacute;", "ń"],
            ["nang;", "∠⃒"],
            ["nap;", "≉"],
            ["napE;", "⩰̸"],
            ["napid;", "≋̸"],
            ["napos;", "ŉ"],
            ["napprox;", "≉"],
            ["natur;", "♮"],
            ["natural;", "♮"],
            ["naturals;", "ℕ"],
            ["nbsp", " "],
            ["nbsp;", " "],
            ["nbump;", "≎̸"],
            ["nbumpe;", "≏̸"],
            ["ncap;", "⩃"],
            ["ncaron;", "ň"],
            ["ncedil;", "ņ"],
            ["ncong;", "≇"],
            ["ncongdot;", "⩭̸"],
            ["ncup;", "⩂"],
            ["ncy;", "н"],
            ["ndash;", "–"],
            ["ne;", "≠"],
            ["neArr;", "⇗"],
            ["nearhk;", "⤤"],
            ["nearr;", "↗"],
            ["nearrow;", "↗"],
            ["nedot;", "≐̸"],
            ["nequiv;", "≢"],
            ["nesear;", "⤨"],
            ["nesim;", "≂̸"],
            ["nexist;", "∄"],
            ["nexists;", "∄"],
            ["nfr;", "𝔫"],
            ["ngE;", "≧̸"],
            ["nge;", "≱"],
            ["ngeq;", "≱"],
            ["ngeqq;", "≧̸"],
            ["ngeqslant;", "⩾̸"],
            ["nges;", "⩾̸"],
            ["ngsim;", "≵"],
            ["ngt;", "≯"],
            ["ngtr;", "≯"],
            ["nhArr;", "⇎"],
            ["nharr;", "↮"],
            ["nhpar;", "⫲"],
            ["ni;", "∋"],
            ["nis;", "⋼"],
            ["nisd;", "⋺"],
            ["niv;", "∋"],
            ["njcy;", "њ"],
            ["nlArr;", "⇍"],
            ["nlE;", "≦̸"],
            ["nlarr;", "↚"],
            ["nldr;", "‥"],
            ["nle;", "≰"],
            ["nleftarrow;", "↚"],
            ["nleftrightarrow;", "↮"],
            ["nleq;", "≰"],
            ["nleqq;", "≦̸"],
            ["nleqslant;", "⩽̸"],
            ["nles;", "⩽̸"],
            ["nless;", "≮"],
            ["nlsim;", "≴"],
            ["nlt;", "≮"],
            ["nltri;", "⋪"],
            ["nltrie;", "⋬"],
            ["nmid;", "∤"],
            ["nopf;", "𝕟"],
            ["not", "¬"],
            ["not;", "¬"],
            ["notin;", "∉"],
            ["notinE;", "⋹̸"],
            ["notindot;", "⋵̸"],
            ["notinva;", "∉"],
            ["notinvb;", "⋷"],
            ["notinvc;", "⋶"],
            ["notni;", "∌"],
            ["notniva;", "∌"],
            ["notnivb;", "⋾"],
            ["notnivc;", "⋽"],
            ["npar;", "∦"],
            ["nparallel;", "∦"],
            ["nparsl;", "⫽⃥"],
            ["npart;", "∂̸"],
            ["npolint;", "⨔"],
            ["npr;", "⊀"],
            ["nprcue;", "⋠"],
            ["npre;", "⪯̸"],
            ["nprec;", "⊀"],
            ["npreceq;", "⪯̸"],
            ["nrArr;", "⇏"],
            ["nrarr;", "↛"],
            ["nrarrc;", "⤳̸"],
            ["nrarrw;", "↝̸"],
            ["nrightarrow;", "↛"],
            ["nrtri;", "⋫"],
            ["nrtrie;", "⋭"],
            ["nsc;", "⊁"],
            ["nsccue;", "⋡"],
            ["nsce;", "⪰̸"],
            ["nscr;", "𝓃"],
            ["nshortmid;", "∤"],
            ["nshortparallel;", "∦"],
            ["nsim;", "≁"],
            ["nsime;", "≄"],
            ["nsimeq;", "≄"],
            ["nsmid;", "∤"],
            ["nspar;", "∦"],
            ["nsqsube;", "⋢"],
            ["nsqsupe;", "⋣"],
            ["nsub;", "⊄"],
            ["nsubE;", "⫅̸"],
            ["nsube;", "⊈"],
            ["nsubset;", "⊂⃒"],
            ["nsubseteq;", "⊈"],
            ["nsubseteqq;", "⫅̸"],
            ["nsucc;", "⊁"],
            ["nsucceq;", "⪰̸"],
            ["nsup;", "⊅"],
            ["nsupE;", "⫆̸"],
            ["nsupe;", "⊉"],
            ["nsupset;", "⊃⃒"],
            ["nsupseteq;", "⊉"],
            ["nsupseteqq;", "⫆̸"],
            ["ntgl;", "≹"],
            ["ntilde", "ñ"],
            ["ntilde;", "ñ"],
            ["ntlg;", "≸"],
            ["ntriangleleft;", "⋪"],
            ["ntrianglelefteq;", "⋬"],
            ["ntriangleright;", "⋫"],
            ["ntrianglerighteq;", "⋭"],
            ["nu;", "ν"],
            ["num;", "#"],
            ["numero;", "№"],
            ["numsp;", " "],
            ["nvDash;", "⊭"],
            ["nvHarr;", "⤄"],
            ["nvap;", "≍⃒"],
            ["nvdash;", "⊬"],
            ["nvge;", "≥⃒"],
            ["nvgt;", ">⃒"],
            ["nvinfin;", "⧞"],
            ["nvlArr;", "⤂"],
            ["nvle;", "≤⃒"],
            ["nvlt;", "<⃒"],
            ["nvltrie;", "⊴⃒"],
            ["nvrArr;", "⤃"],
            ["nvrtrie;", "⊵⃒"],
            ["nvsim;", "∼⃒"],
            ["nwArr;", "⇖"],
            ["nwarhk;", "⤣"],
            ["nwarr;", "↖"],
            ["nwarrow;", "↖"],
            ["nwnear;", "⤧"],
        ],
        [
            ["oS;", "Ⓢ"],
            ["oacute", "ó"],
            ["oacute;", "ó"],
            ["oast;", "⊛"],
            ["ocir;", "⊚"],
            ["ocirc", "ô"],
            ["ocirc;", "ô"],
            ["ocy;", "о"],
            ["odash;", "⊝"],
            ["odblac;", "ő"],
            ["odiv;", "⨸"],
            ["odot;", "⊙"],
            ["odsold;", "⦼"],
            ["oelig;", "œ"],
            ["ofcir;", "⦿"],
            ["ofr;", "𝔬"],
            ["ogon;", "˛"],
            ["ograve", "ò"],
            ["ograve;", "ò"],
            ["ogt;", "⧁"],
            ["ohbar;", "⦵"],
            ["ohm;", "Ω"],
            ["oint;", "∮"],
            ["olarr;", "↺"],
            ["olcir;", "⦾"],
            ["olcross;", "⦻"],
            ["oline;", "‾"],
            ["olt;", "⧀"],
            ["omacr;", "ō"],
            ["omega;", "ω"],
            ["omicron;", "ο"],
            ["omid;", "⦶"],
            ["ominus;", "⊖"],
            ["oopf;", "𝕠"],
            ["opar;", "⦷"],
            ["operp;", "⦹"],
            ["oplus;", "⊕"],
            ["or;", "∨"],
            ["orarr;", "↻"],
            ["ord;", "⩝"],
            ["order;", "ℴ"],
            ["orderof;", "ℴ"],
            ["ordf", "ª"],
            ["ordf;", "ª"],
            ["ordm", "º"],
            ["ordm;", "º"],
            ["origof;", "⊶"],
            ["oror;", "⩖"],
            ["orslope;", "⩗"],
            ["orv;", "⩛"],
            ["oscr;", "ℴ"],
            ["oslash", "ø"],
            ["oslash;", "ø"],
            ["osol;", "⊘"],
            ["otilde", "õ"],
            ["otilde;", "õ"],
            ["otimes;", "⊗"],
            ["otimesas;", "⨶"],
            ["ouml", "ö"],
            ["ouml;", "ö"],
            ["ovbar;", "⌽"],
        ],
        [
            ["par;", "∥"],
            ["para", "¶"],
            ["para;", "¶"],
            ["parallel;", "∥"],
            ["parsim;", "⫳"],
            ["parsl;", "⫽"],
            ["part;", "∂"],
            ["pcy;", "п"],
            ["percnt;", "%"],
            ["period;", "."],
            ["permil;", "‰"],
            ["perp;", "⊥"],
            ["pertenk;", "‱"],
            ["pfr;", "𝔭"],
            ["phi;", "φ"],
            ["phiv;", "ϕ"],
            ["phmmat;", "ℳ"],
            ["phone;", "☎"],
            ["pi;", "π"],
            ["pitchfork;", "⋔"],
            ["piv;", "ϖ"],
            ["planck;", "ℏ"],
            ["planckh;", "ℎ"],
            ["plankv;", "ℏ"],
            ["plus;", "+"],
            ["plusacir;", "⨣"],
            ["plusb;", "⊞"],
            ["pluscir;", "⨢"],
            ["plusdo;", "∔"],
            ["plusdu;", "⨥"],
            ["pluse;", "⩲"],
            ["plusmn", "±"],
            ["plusmn;", "±"],
            ["plussim;", "⨦"],
            ["plustwo;", "⨧"],
            ["pm;", "±"],
            ["pointint;", "⨕"],
            ["popf;", "𝕡"],
            ["pound", "£"],
            ["pound;", "£"],
            ["pr;", "≺"],
            ["prE;", "⪳"],
            ["prap;", "⪷"],
            ["prcue;", "≼"],
            ["pre;", "⪯"],
            ["prec;", "≺"],
            ["precapprox;", "⪷"],
            ["preccurlyeq;", "≼"],
            ["preceq;", "⪯"],
            ["precnapprox;", "⪹"],
            ["precneqq;", "⪵"],
            ["precnsim;", "⋨"],
            ["precsim;", "≾"],
            ["prime;", "′"],
            ["primes;", "ℙ"],
            ["prnE;", "⪵"],
            ["prnap;", "⪹"],
            ["prnsim;", "⋨"],
            ["prod;", "∏"],
            ["profalar;", "⌮"],
            ["profline;", "⌒"],
            ["profsurf;", "⌓"],
            ["prop;", "∝"],
            ["propto;", "∝"],
            ["prsim;", "≾"],
            ["prurel;", "⊰"],
            ["pscr;", "𝓅"],
            ["psi;", "ψ"],
            ["puncsp;", " "],
        ],
        [
            ["qfr;", "𝔮"],
            ["qint;", "⨌"],
            ["qopf;", "𝕢"],
            ["qprime;", "⁗"],
            ["qscr;", "𝓆"],
            ["quaternions;", "ℍ"],
            ["quatint;", "⨖"],
            ["quest;", "?"],
            ["questeq;", "≟"],
            ["quot", "\""],
            ["quot;", "\""],
        ],
        [
            ["rAarr;", "⇛"],
            ["rArr;", "⇒"],
            ["rAtail;", "⤜"],
            ["rBarr;", "⤏"],
            ["rHar;", "⥤"],
            ["race;", "∽̱"],
            ["racute;", "ŕ"],
            ["radic;", "√"],
            ["raemptyv;", "⦳"],
            ["rang;", "⟩"],
            ["rangd;", "⦒"],
            ["range;", "⦥"],
            ["rangle;", "⟩"],
            ["raquo", "»"],
            ["raquo;", "»"],
            ["rarr;", "→"],
            ["rarrap;", "⥵"],
            ["rarrb;", "⇥"],
            ["rarrbfs;", "⤠"],
            ["rarrc;", "⤳"],
            ["rarrfs;", "⤞"],
            ["rarrhk;", "↪"],
            ["rarrlp;", "↬"],
            ["rarrpl;", "⥅"],
            ["rarrsim;", "⥴"],
            ["rarrtl;", "↣"],
            ["rarrw;", "↝"],
            ["ratail;", "⤚"],
            ["ratio;", "∶"],
            ["rationals;", "ℚ"],
            ["rbarr;", "⤍"],
            ["rbbrk;", "❳"],
            ["rbrace;", "}"],
            ["rbrack;", "]"],
            ["rbrke;", "⦌"],
            ["rbrksld;", "⦎"],
            ["rbrkslu;", "⦐"],
            ["rcaron;", "ř"],
            ["rcedil;", "ŗ"],
            ["rceil;", "⌉"],
            ["rcub;", "}"],
            ["rcy;", "р"],
            ["rdca;", "⤷"],
            ["rdldhar;", "⥩"],
            ["rdquo;", "”"],
            ["rdquor;", "”"],
            ["rdsh;", "↳"],
            ["real;", "ℜ"],
            ["realine;", "ℛ"],
            ["realpart;", "ℜ"],
            ["reals;", "ℝ"],
            ["rect;", "▭"],
            ["reg", "®"],
            ["reg;", "®"],
            ["rfisht;", "⥽"],
            ["rfloor;", "⌋"],
            ["rfr;", "𝔯"],
            ["rhard;", "⇁"],
            ["rharu;", "⇀"],
            ["rharul;", "⥬"],
            ["rho;", "ρ"],
            ["rhov;", "ϱ"],
            ["rightarrow;", "→"],
            ["rightarrowtail;", "↣"],
            ["rightharpoondown;", "⇁"],
            ["rightharpoonup;", "⇀"],
            ["rightleftarrows;", "⇄"],
            ["rightleftharpoons;", "⇌"],
            ["rightrightarrows;", "⇉"],
            ["rightsquigarrow;", "↝"],
            ["rightthreetimes;", "⋌"],
            ["ring;", "˚"],
            ["risingdotseq;", "≓"],
            ["rlarr;", "⇄"],
            ["rlhar;", "⇌"],
            ["rlm;", "‏"],
            ["rmoust;", "⎱"],
            ["rmoustache;", "⎱"],
            ["rnmid;", "⫮"],
            ["roang;", "⟭"],
            ["roarr;", "⇾"],
            ["robrk;", "⟧"],
            ["ropar;", "⦆"],
            ["ropf;", "𝕣"],
            ["roplus;", "⨮"],
            ["rotimes;", "⨵"],
            ["rpar;", ")"],
            ["rpargt;", "⦔"],
            ["rppolint;", "⨒"],
            ["rrarr;", "⇉"],
            ["rsaquo;", "›"],
            ["rscr;", "𝓇"],
            ["rsh;", "↱"],
            ["rsqb;", "]"],
            ["rsquo;", "’"],
            ["rsquor;", "’"],
            ["rthree;", "⋌"],
            ["rtimes;", "⋊"],
            ["rtri;", "▹"],
            ["rtrie;", "⊵"],
            ["rtrif;", "▸"],
            ["rtriltri;", "⧎"],
            ["ruluhar;", "⥨"],
            ["rx;", "℞"],
        ],
        [
            ["sacute;", "ś"],
            ["sbquo;", "‚"],
            ["sc;", "≻"],
            ["scE;", "⪴"],
            ["scap;", "⪸"],
            ["scaron;", "š"],
            ["sccue;", "≽"],
            ["sce;", "⪰"],
            ["scedil;", "ş"],
            ["scirc;", "ŝ"],
            ["scnE;", "⪶"],
            ["scnap;", "⪺"],
            ["scnsim;", "⋩"],
            ["scpolint;", "⨓"],
            ["scsim;", "≿"],
            ["scy;", "с"],
            ["sdot;", "⋅"],
            ["sdotb;", "⊡"],
            ["sdote;", "⩦"],
            ["seArr;", "⇘"],
            ["searhk;", "⤥"],
            ["searr;", "↘"],
            ["searrow;", "↘"],
            ["sect", "§"],
            ["sect;", "§"],
            ["semi;", ";"],
            ["seswar;", "⤩"],
            ["setminus;", "∖"],
            ["setmn;", "∖"],
            ["sext;", "✶"],
            ["sfr;", "𝔰"],
            ["sfrown;", "⌢"],
            ["sharp;", "♯"],
            ["shchcy;", "щ"],
            ["shcy;", "ш"],
            ["shortmid;", "∣"],
            ["shortparallel;", "∥"],
            ["shy", "­"],
            ["shy;", "­"],
            ["sigma;", "σ"],
            ["sigmaf;", "ς"],
            ["sigmav;", "ς"],
            ["sim;", "∼"],
            ["simdot;", "⩪"],
            ["sime;", "≃"],
            ["simeq;", "≃"],
            ["simg;", "⪞"],
            ["simgE;", "⪠"],
            ["siml;", "⪝"],
            ["simlE;", "⪟"],
            ["simne;", "≆"],
            ["simplus;", "⨤"],
            ["simrarr;", "⥲"],
            ["slarr;", "←"],
            ["smallsetminus;", "∖"],
            ["smashp;", "⨳"],
            ["smeparsl;", "⧤"],
            ["smid;", "∣"],
            ["smile;", "⌣"],
            ["smt;", "⪪"],
            ["smte;", "⪬"],
            ["smtes;", "⪬︀"],
            ["softcy;", "ь"],
            ["sol;", "/"],
            ["solb;", "⧄"],
            ["solbar;", "⌿"],
            ["sopf;", "𝕤"],
            ["spades;", "♠"],
            ["spadesuit;", "♠"],
            ["spar;", "∥"],
            ["sqcap;", "⊓"],
            ["sqcaps;", "⊓︀"],
            ["sqcup;", "⊔"],
            ["sqcups;", "⊔︀"],
            ["sqsub;", "⊏"],
            ["sqsube;", "⊑"],
            ["sqsubset;", "⊏"],
            ["sqsubseteq;", "⊑"],
            ["sqsup;", "⊐"],
            ["sqsupe;", "⊒"],
            ["sqsupset;", "⊐"],
            ["sqsupseteq;", "⊒"],
            ["squ;", "□"],
            ["square;", "□"],
            ["squarf;", "▪"],
            ["squf;", "▪"],
            ["srarr;", "→"],
            ["sscr;", "𝓈"],
            ["ssetmn;", "∖"],
            ["ssmile;", "⌣"],
            ["sstarf;", "⋆"],
            ["star;", "☆"],
            ["starf;", "★"],
            ["straightepsilon;", "ϵ"],
            ["straightphi;", "ϕ"],
            ["strns;", "¯"],
            ["sub;", "⊂"],
            ["subE;", "⫅"],
            ["subdot;", "⪽"],
            ["sube;", "⊆"],
            ["subedot;", "⫃"],
            ["submult;", "⫁"],
            ["subnE;", "⫋"],
            ["subne;", "⊊"],
            ["subplus;", "⪿"],
            ["subrarr;", "⥹"],
            ["subset;", "⊂"],
            ["subseteq;", "⊆"],
            ["subseteqq;", "⫅"],
            ["subsetneq;", "⊊"],
            ["subsetneqq;", "⫋"],
            ["subsim;", "⫇"],
            ["subsub;", "⫕"],
            ["subsup;", "⫓"],
            ["succ;", "≻"],
            ["succapprox;", "⪸"],
            ["succcurlyeq;", "≽"],
            ["succeq;", "⪰"],
            ["succnapprox;", "⪺"],
            ["succneqq;", "⪶"],
            ["succnsim;", "⋩"],
            ["succsim;", "≿"],
            ["sum;", "∑"],
            ["sung;", "♪"],
            ["sup1", "¹"],
            ["sup1;", "¹"],
            ["sup2", "²"],
            ["sup2;", "²"],
            ["sup3", "³"],
            ["sup3;", "³"],
            ["sup;", "⊃"],
            ["supE;", "⫆"],
            ["supdot;", "⪾"],
            ["supdsub;", "⫘"],
            ["supe;", "⊇"],
            ["supedot;", "⫄"],
            ["suphsol;", "⟉"],
            ["suphsub;", "⫗"],
            ["suplarr;", "⥻"],
            ["supmult;", "⫂"],
            ["supnE;", "⫌"],
            ["supne;", "⊋"],
            ["supplus;", "⫀"],
            ["supset;", "⊃"],
            ["supseteq;", "⊇"],
            ["supseteqq;", "⫆"],
            ["supsetneq;", "⊋"],
            ["supsetneqq;", "⫌"],
            ["supsim;", "⫈"],
            ["supsub;", "⫔"],
            ["supsup;", "⫖"],
            ["swArr;", "⇙"],
            ["swarhk;", "⤦"],
            ["swarr;", "↙"],
            ["swarrow;", "↙"],
            ["swnwar;", "⤪"],
            ["szlig", "ß"],
            ["szlig;", "ß"],
        ],
        [
            ["target;", "⌖"],
            ["tau;", "τ"],
            ["tbrk;", "⎴"],
            ["tcaron;", "ť"],
            ["tcedil;", "ţ"],
            ["tcy;", "т"],
            ["tdot;", "⃛"],
            ["telrec;", "⌕"],
            ["tfr;", "𝔱"],
            ["there4;", "∴"],
            ["therefore;", "∴"],
            ["theta;", "θ"],
            ["thetasym;", "ϑ"],
            ["thetav;", "ϑ"],
            ["thickapprox;", "≈"],
            ["thicksim;", "∼"],
            ["thinsp;", " "],
            ["thkap;", "≈"],
            ["thksim;", "∼"],
            ["thorn", "þ"],
            ["thorn;", "þ"],
            ["tilde;", "˜"],
            ["times", "×"],
            ["times;", "×"],
            ["timesb;", "⊠"],
            ["timesbar;", "⨱"],
            ["timesd;", "⨰"],
            ["tint;", "∭"],
            ["toea;", "⤨"],
            ["top;", "⊤"],
            ["topbot;", "⌶"],
            ["topcir;", "⫱"],
            ["topf;", "𝕥"],
            ["topfork;", "⫚"],
            ["tosa;", "⤩"],
            ["tprime;", "‴"],
            ["trade;", "™"],
            ["triangle;", "▵"],
            ["triangledown;", "▿"],
            ["triangleleft;", "◃"],
            ["trianglelefteq;", "⊴"],
            ["triangleq;", "≜"],
            ["triangleright;", "▹"],
            ["trianglerighteq;", "⊵"],
            ["tridot;", "◬"],
            ["trie;", "≜"],
            ["triminus;", "⨺"],
            ["triplus;", "⨹"],
            ["trisb;", "⧍"],
            ["tritime;", "⨻"],
            ["trpezium;", "⏢"],
            ["tscr;", "𝓉"],
            ["tscy;", "ц"],
            ["tshcy;", "ћ"],
            ["tstrok;", "ŧ"],
            ["twixt;", "≬"],
            ["twoheadleftarrow;", "↞"],
            ["twoheadrightarrow;", "↠"],
        ],
        [
            ["uArr;", "⇑"],
            ["uHar;", "⥣"],
            ["uacute", "ú"],
            ["uacute;", "ú"],
            ["uarr;", "↑"],
            ["ubrcy;", "ў"],
            ["ubreve;", "ŭ"],
            ["ucirc", "û"],
            ["ucirc;", "û"],
            ["ucy;", "у"],
            ["udarr;", "⇅"],
            ["udblac;", "ű"],
            ["udhar;", "⥮"],
            ["ufisht;", "⥾"],
            ["ufr;", "𝔲"],
            ["ugrave", "ù"],
            ["ugrave;", "ù"],
            ["uharl;", "↿"],
            ["uharr;", "↾"],
            ["uhblk;", "▀"],
            ["ulcorn;", "⌜"],
            ["ulcorner;", "⌜"],
            ["ulcrop;", "⌏"],
            ["ultri;", "◸"],
            ["umacr;", "ū"],
            ["uml", "¨"],
            ["uml;", "¨"],
            ["uogon;", "ų"],
            ["uopf;", "𝕦"],
            ["uparrow;", "↑"],
            ["updownarrow;", "↕"],
            ["upharpoonleft;", "↿"],
            ["upharpoonright;", "↾"],
            ["uplus;", "⊎"],
            ["upsi;", "υ"],
            ["upsih;", "ϒ"],
            ["upsilon;", "υ"],
            ["upuparrows;", "⇈"],
            ["urcorn;", "⌝"],
            ["urcorner;", "⌝"],
            ["urcrop;", "⌎"],
            ["uring;", "ů"],
            ["urtri;", "◹"],
            ["uscr;", "𝓊"],
            ["utdot;", "⋰"],
            ["utilde;", "ũ"],
            ["utri;", "▵"],
            ["utrif;", "▴"],
            ["uuarr;", "⇈"],
            ["uuml", "ü"],
            ["uuml;", "ü"],
            ["uwangle;", "⦧"],
        ],
        [
            ["vArr;", "⇕"],
            ["vBar;", "⫨"],
            ["vBarv;", "⫩"],
            ["vDash;", "⊨"],
            ["vangrt;", "⦜"],
            ["varepsilon;", "ϵ"],
            ["varkappa;", "ϰ"],
            ["varnothing;", "∅"],
            ["varphi;", "ϕ"],
            ["varpi;", "ϖ"],
            ["varpropto;", "∝"],
            ["varr;", "↕"],
            ["varrho;", "ϱ"],
            ["varsigma;", "ς"],
            ["varsubsetneq;", "⊊︀"],
            ["varsubsetneqq;", "⫋︀"],
            ["varsupsetneq;", "⊋︀"],
            ["varsupsetneqq;", "⫌︀"],
            ["vartheta;", "ϑ"],
            ["vartriangleleft;", "⊲"],
            ["vartriangleright;", "⊳"],
            ["vcy;", "в"],
            ["vdash;", "⊢"],
            ["vee;", "∨"],
            ["veebar;", "⊻"],
            ["veeeq;", "≚"],
            ["vellip;", "⋮"],
            ["verbar;", "|"],
            ["vert;", "|"],
            ["vfr;", "𝔳"],
            ["vltri;", "⊲"],
            ["vnsub;", "⊂⃒"],
            ["vnsup;", "⊃⃒"],
            ["vopf;", "𝕧"],
            ["vprop;", "∝"],
            ["vrtri;", "⊳"],
            ["vscr;", "𝓋"],
            ["vsubnE;", "⫋︀"],
            ["vsubne;", "⊊︀"],
            ["vsupnE;", "⫌︀"],
            ["vsupne;", "⊋︀"],
            ["vzigzag;", "⦚"],
        ],
        [
            ["wcirc;", "ŵ"],
            ["wedbar;", "⩟"],
            ["wedge;", "∧"],
            ["wedgeq;", "≙"],
            ["weierp;", "℘"],
            ["wfr;", "𝔴"],
            ["wopf;", "𝕨"],
            ["wp;", "℘"],
            ["wr;", "≀"],
            ["wreath;", "≀"],
            ["wscr;", "𝓌"],
        ],
        [
            ["xcap;", "⋂"],
            ["xcirc;", "◯"],
            ["xcup;", "⋃"],
            ["xdtri;", "▽"],
            ["xfr;", "𝔵"],
            ["xhArr;", "⟺"],
            ["xharr;", "⟷"],
            ["xi;", "ξ"],
            ["xlArr;", "⟸"],
            ["xlarr;", "⟵"],
            ["xmap;", "⟼"],
            ["xnis;", "⋻"],
            ["xodot;", "⨀"],
            ["xopf;", "𝕩"],
            ["xoplus;", "⨁"],
            ["xotime;", "⨂"],
            ["xrArr;", "⟹"],
            ["xrarr;", "⟶"],
            ["xscr;", "𝓍"],
            ["xsqcup;", "⨆"],
            ["xuplus;", "⨄"],
            ["xutri;", "△"],
            ["xvee;", "⋁"],
            ["xwedge;", "⋀"],
        ],
        [
            ["yacute", "ý"],
            ["yacute;", "ý"],
            ["yacy;", "я"],
            ["ycirc;", "ŷ"],
            ["ycy;", "ы"],
            ["yen", "¥"],
            ["yen;", "¥"],
            ["yfr;", "𝔶"],
            ["yicy;", "ї"],
            ["yopf;", "𝕪"],
            ["yscr;", "𝓎"],
            ["yucy;", "ю"],
            ["yuml", "ÿ"],
            ["yuml;", "ÿ"],
        ],
        [
            ["zacute;", "ź"],
            ["zcaron;", "ž"],
            ["zcy;", "з"],
            ["zdot;", "ż"],
            ["zeetrf;", "ℨ"],
            ["zeta;", "ζ"],
            ["zfr;", "𝔷"],
            ["zhcy;", "ж"],
            ["zigrarr;", "⇝"],
            ["zopf;", "𝕫"],
            ["zscr;", "𝓏"],
            ["zwj;", "‍"],
            ["zwnj;", "‌"],
        ],
    ]

    constant WHE_REPLACEMENT to "\uFFFD"
    constant WHE_MAX_TEXT to 200000
    constant WHE_MAX_UNESCAPE_TEXT to 1600000
    constant WHE_MAX_ENTITY_NAME to 32
    constant WHE_MAX_ATTRS to 1024
    constant WHE_MAX_ATTR_NAME to 256
    constant WHE_VOID_TAGS to ["area", "base", "br", "col", "embed", "hr", "img", "input", "link", "meta", "param", "source", "track", "wbr"]
    constant WHE_OPTION_KEYS to ["self_closing", "self_close", "selfclosing", "void", "escape_content", "escape", "escaped", "raw", "content", "body", "text", "quote", "decode_entities", "decode", "unescape"]
    constant WHE_CP1252 to ["€", nothing, "‚", "ƒ", "„", "…", "†", "‡", "ˆ", "‰", "Š", "‹", "Œ", nothing, "Ž", nothing, nothing, "‘", "’", "“", "”", "•", "–", "—", "˜", "™", "š", "›", "œ", nothing, "ž", "Ÿ"]

    set _whe_entity_lookup to collections.defaultdict(nothing)
    set _whe_entity_lengths to []
    set _whe_entity_lookup_ready to no

    to _whe_slice(source, start, count)
        set whe_slice_total to length(source)
        if start < 0 or start >= whe_slice_total or count <= 0 then
            give back ""
        end
        set whe_slice_count to count
        if whe_slice_count > whe_slice_total - start then
            set whe_slice_count to whe_slice_total - start
        end
        give back text.slice(source, start, whe_slice_count)
    end

    to _whe_fail(reason)
        assert(no, "web_html_escape: " + reason)
        give back nothing
    end

    to _whe_text_bounded(value, label, limit)
        if value is nothing then
            give back ""
        end
        if is_text(value) then
            if length(value) > limit then
                _whe_fail(label + " exceeds the maximum text length of " + to_text(limit))
            end
            give back value
        end
        if is_number(value) or type_of(value) is "yes/no" then
            give back to_text(value)
        end
        _whe_fail(label + " must be text, a number, or a boolean")
        give back ""
    end

    to _whe_text(value, label)
        give back _whe_text_bounded(value, label, WHE_MAX_TEXT)
    end

    to _whe_has_field(record, key)
        if not is_record(record) then
            give back no
        end
        give back key is in keys(record)
    end

    to _whe_field(record, key, fallback)
        if _whe_has_field(record, key) then
            give back collections.field(record, key)
        end
        give back fallback
    end

    to _whe_option(options, names, fallback)
        if not is_record(options) then
            give back fallback
        end
        for each whe_option_name in names
            if _whe_has_field(options, whe_option_name) then
                give back collections.field(options, whe_option_name)
            end
        end
        give back fallback
    end

    to _whe_is_yes(value)
        if value is yes then
            give back yes
        end
        if value is no or value is nothing then
            give back no
        end
        if is_number(value) then
            if value is 0 then
                give back no
            end
            give back yes
        end
        if is_text(value) then
            set whe_yes_word to lowercase(trim(value))
            if whe_yes_word is "yes" or whe_yes_word is "true" or whe_yes_word is "1" or whe_yes_word is "on" then
                give back yes
            end
        end
        give back no
    end

    to _whe_hex_digit_byte(value)
        if value < 10 then
            give back 48 + value
        end
        give back 55 + value
    end

    to _whe_escape(value, attribute_mode, quote_mode)
        set whe_escape_text to _whe_text(value, "escape input")
        set whe_escape_output to []
        set whe_escape_quotes to yes
        if quote_mode is no then
            set whe_escape_quotes to no
        end
        set whe_escape_bytes to bytes.from_text(whe_escape_text)
        set whe_escape_total to length(whe_escape_bytes)
        set whe_escape_index to 0
        while whe_escape_index < whe_escape_total
            set whe_escape_byte to whe_escape_bytes[whe_escape_index]
            if whe_escape_byte is 38 then
                append("whe_escape_output", 38)
                append("whe_escape_output", 97)
                append("whe_escape_output", 109)
                append("whe_escape_output", 112)
                append("whe_escape_output", 59)
            else if whe_escape_byte is 60 then
                append("whe_escape_output", 38)
                append("whe_escape_output", 108)
                append("whe_escape_output", 116)
                append("whe_escape_output", 59)
            else if whe_escape_byte is 62 then
                append("whe_escape_output", 38)
                append("whe_escape_output", 103)
                append("whe_escape_output", 116)
                append("whe_escape_output", 59)
            else if whe_escape_byte is 34 and whe_escape_quotes then
                append("whe_escape_output", 38)
                append("whe_escape_output", 113)
                append("whe_escape_output", 117)
                append("whe_escape_output", 111)
                append("whe_escape_output", 116)
                append("whe_escape_output", 59)
            else if whe_escape_byte is 39 and whe_escape_quotes then
                append("whe_escape_output", 38)
                append("whe_escape_output", 35)
                append("whe_escape_output", 120)
                append("whe_escape_output", 50)
                append("whe_escape_output", 55)
                append("whe_escape_output", 59)
            else if attribute_mode then
                if whe_escape_byte is 0 then
                    append("whe_escape_output", 38)
                    append("whe_escape_output", 35)
                    append("whe_escape_output", 120)
                    append("whe_escape_output", 70)
                    append("whe_escape_output", 70)
                    append("whe_escape_output", 70)
                    append("whe_escape_output", 68)
                    append("whe_escape_output", 59)
                else if whe_escape_byte < 32 or whe_escape_byte is 127 then
                    append("whe_escape_output", 38)
                    append("whe_escape_output", 35)
                    append("whe_escape_output", 120)
                    append("whe_escape_output", _whe_hex_digit_byte(math.floor(whe_escape_byte / 16)))
                    append("whe_escape_output", _whe_hex_digit_byte(whe_escape_byte % 16))
                    append("whe_escape_output", 59)
                else
                    append("whe_escape_output", whe_escape_byte)
                end
            else
                append("whe_escape_output", whe_escape_byte)
            end
            set whe_escape_index to whe_escape_index + 1
        end
        give back bytes.text(whe_escape_output)
    end

    to escape_html(value, options)
        if _whe_has_field(options, "quote") then
            if not _whe_is_yes(collections.field(options, "quote")) then
                give back _whe_escape(value, no, no)
            end
        end
        give back _whe_escape(value, no, yes)
    end

    to escape_attr(value, options)
        give back _whe_escape(value, yes, yes)
    end

    to _whe_is_hex_byte(byte)
        if byte >= 48 and byte <= 57 then
            give back yes
        end
        if byte >= 65 and byte <= 70 then
            give back yes
        end
        if byte >= 97 and byte <= 102 then
            give back yes
        end
        give back no
    end

    to _whe_hex_byte_value(byte)
        if byte <= 57 then
            give back byte - 48
        end
        if byte <= 70 then
            give back byte - 55
        end
        give back byte - 87
    end

    to _whe_is_digit_byte(byte)
        if byte >= 48 and byte <= 57 then
            give back yes
        end
        give back no
    end

    to _whe_is_entity_name_byte(byte)
        if byte >= 48 and byte <= 57 then
            give back yes
        end
        if byte >= 65 and byte <= 90 then
            give back yes
        end
        if byte >= 97 and byte <= 122 then
            give back yes
        end
        give back no
    end

    to _whe_is_noncharacter(codepoint)
        if codepoint >= 64976 and codepoint <= 65007 then
            give back yes
        end
        set whe_nc_tail to codepoint % 65536
        if whe_nc_tail is 65534 or whe_nc_tail is 65535 then
            give back yes
        end
        give back no
    end

    to _whe_is_dropped_control(codepoint)
        if codepoint >= 1 and codepoint <= 8 then
            give back yes
        end
        if codepoint is 11 then
            give back yes
        end
        if codepoint >= 14 and codepoint <= 31 then
            give back yes
        end
        if codepoint is 127 then
            give back yes
        end
        give back no
    end

    to _whe_utf8_text(codepoint)
        set whe_utf8_bytes to []
        if codepoint < 128 then
            set whe_utf8_bytes to push(whe_utf8_bytes, codepoint)
        else if codepoint < 2048 then
            set whe_utf8_bytes to push(whe_utf8_bytes, 192 + math.floor(codepoint / 64))
            set whe_utf8_bytes to push(whe_utf8_bytes, 128 + codepoint % 64)
        else if codepoint < 65536 then
            set whe_utf8_bytes to push(whe_utf8_bytes, 224 + math.floor(codepoint / 4096))
            set whe_utf8_bytes to push(whe_utf8_bytes, 128 + math.floor(codepoint / 64) % 64)
            set whe_utf8_bytes to push(whe_utf8_bytes, 128 + codepoint % 64)
        else
            set whe_utf8_bytes to push(whe_utf8_bytes, 240 + math.floor(codepoint / 262144))
            set whe_utf8_bytes to push(whe_utf8_bytes, 128 + math.floor(codepoint / 4096) % 64)
            set whe_utf8_bytes to push(whe_utf8_bytes, 128 + math.floor(codepoint / 64) % 64)
            set whe_utf8_bytes to push(whe_utf8_bytes, 128 + codepoint % 64)
        end
        give back bytes.text(whe_utf8_bytes)
    end

    to _whe_codepoint_text(codepoint)
        if codepoint is 0 then
            give back WHE_REPLACEMENT
        end
        if codepoint > 1114111 then
            give back WHE_REPLACEMENT
        end
        if codepoint >= 55296 and codepoint <= 57343 then
            give back WHE_REPLACEMENT
        end
        if _whe_is_noncharacter(codepoint) then
            give back ""
        end
        if _whe_is_dropped_control(codepoint) then
            give back ""
        end
        if codepoint >= 128 and codepoint <= 159 then
            set whe_cp1252_value to WHE_CP1252[codepoint - 128]
            if whe_cp1252_value is not nothing then
                give back whe_cp1252_value
            end
        end
        give back _whe_utf8_text(codepoint)
    end

    to _whe_numeric_entity(source_bytes, amp_index)
        set whe_num_total to length(source_bytes)
        set whe_num_index to amp_index + 1
        if whe_num_index >= whe_num_total then
            give back nothing
        end
        if source_bytes[whe_num_index] is not 35 then
            give back nothing
        end
        set whe_num_index to whe_num_index + 1
        set whe_num_hex to no
        if whe_num_index < whe_num_total then
            set whe_num_marker to source_bytes[whe_num_index]
            if whe_num_marker is 120 or whe_num_marker is 88 then
                set whe_num_hex to yes
                set whe_num_index to whe_num_index + 1
            end
        end
        set whe_num_base to 10
        if whe_num_hex then
            set whe_num_base to 16
        end
        set whe_num_start to whe_num_index
        set whe_num_value to 0
        set whe_num_overflow to no
        while whe_num_index < whe_num_total
            set whe_num_byte to source_bytes[whe_num_index]
            if whe_num_hex then
                if not _whe_is_hex_byte(whe_num_byte) then
                    break
                end
                set whe_num_digit to _whe_hex_byte_value(whe_num_byte)
            else
                if not _whe_is_digit_byte(whe_num_byte) then
                    break
                end
                set whe_num_digit to whe_num_byte - 48
            end
            if not whe_num_overflow then
                set whe_num_value to whe_num_value * whe_num_base + whe_num_digit
                if whe_num_value > 1114111 then
                    set whe_num_overflow to yes
                end
            end
            set whe_num_index to whe_num_index + 1
        end
        if whe_num_index is whe_num_start then
            give back nothing
        end
        if whe_num_index < whe_num_total then
            if source_bytes[whe_num_index] is 59 then
                set whe_num_index to whe_num_index + 1
            end
        end
        if whe_num_overflow then
            give back {value: WHE_REPLACEMENT, stop: whe_num_index}
        end
        give back {value: _whe_codepoint_text(whe_num_value), stop: whe_num_index}
    end

    to _whe_entity_lookup_map()
        if _whe_entity_lookup_ready then
            give back _whe_entity_lookup
        end
        set whe_lookup_length_flags to collections.defaultdict(no)
        for each whe_lookup_group in WHE_ENTITY_GROUPS
            for each whe_lookup_pair in whe_lookup_group
                set _whe_entity_lookup to collections.put(_whe_entity_lookup, whe_lookup_pair[0], whe_lookup_pair[1])
                set whe_lookup_length_flags to collections.put(whe_lookup_length_flags, length(whe_lookup_pair[0]), yes)
            end
        end
        set whe_lookup_lengths to []
        set whe_lookup_length_cursor to WHE_MAX_ENTITY_NAME + 1
        while whe_lookup_length_cursor >= 1
            if collections.get(whe_lookup_length_flags, whe_lookup_length_cursor).value then
                append("whe_lookup_lengths", whe_lookup_length_cursor)
            end
            set whe_lookup_length_cursor to whe_lookup_length_cursor - 1
        end
        set _whe_entity_lengths to whe_lookup_lengths
        set _whe_entity_lookup_ready to yes
        give back _whe_entity_lookup
    end

    to _whe_named_entity(source_bytes, amp_index, lookup)
        set whe_name_total to length(source_bytes)
        set whe_name_after to amp_index + 1
        set whe_name_run to 0
        while whe_name_after + whe_name_run < whe_name_total and whe_name_run < WHE_MAX_ENTITY_NAME
            set whe_name_byte to source_bytes[whe_name_after + whe_name_run]
            if not _whe_is_entity_name_byte(whe_name_byte) then
                break
            end
            set whe_name_run to whe_name_run + 1
        end
        set whe_name_available to whe_name_run
        if whe_name_after + whe_name_available < whe_name_total then
            if source_bytes[whe_name_after + whe_name_available] is 59 then
                set whe_name_available to whe_name_available + 1
            end
        end
        if whe_name_available is 0 then
            give back nothing
        end
        set whe_name_parts to []
        set whe_name_index to 0
        while whe_name_index < whe_name_available
            append("whe_name_parts", source_bytes[whe_name_after + whe_name_index])
            set whe_name_index to whe_name_index + 1
        end
        set whe_name_candidate to bytes.text(whe_name_parts)
        set whe_name_exact to collections.get(lookup, whe_name_candidate)
        if whe_name_exact.value is not nothing then
            give back {value: whe_name_exact.value, stop: whe_name_after + length(whe_name_candidate)}
        end
        if whe_name_available < 2 then
            give back nothing
        end
        set whe_name_best_length to 0
        set whe_name_best_value to nothing
        for each whe_name_length in _whe_entity_lengths
            if whe_name_length <= whe_name_available then
                set whe_name_prefix to text.slice(whe_name_candidate, 0, whe_name_length)
                set whe_name_prefix_entry to collections.get(lookup, whe_name_prefix)
                if whe_name_prefix_entry.value is not nothing then
                    set whe_name_best_length to whe_name_length
                    set whe_name_best_value to whe_name_prefix_entry.value
                    break
                end
            end
        end
        if whe_name_best_length is 0 then
            give back nothing
        end
        give back {value: whe_name_best_value, stop: whe_name_after + whe_name_best_length}
    end

    to unescape_html(value, options)
        set whe_unescape_text to _whe_text_bounded(value, "unescape input", WHE_MAX_UNESCAPE_TEXT)
        set whe_unescape_bytes to bytes.from_text(whe_unescape_text)
        set whe_unescape_total to length(whe_unescape_bytes)
        set whe_unescape_output to []
        set whe_unescape_entity_map to _whe_entity_lookup_map()
        set whe_unescape_index to 0
        while whe_unescape_index < whe_unescape_total
            set whe_unescape_byte to whe_unescape_bytes[whe_unescape_index]
            if whe_unescape_byte is not 38 then
                append("whe_unescape_output", whe_unescape_byte)
                set whe_unescape_index to whe_unescape_index + 1
            else
                set whe_unescape_entity to nothing
                if whe_unescape_index + 1 < whe_unescape_total then
                    if whe_unescape_bytes[whe_unescape_index + 1] is 35 then
                        set whe_unescape_entity to _whe_numeric_entity(whe_unescape_bytes, whe_unescape_index)
                    else
                        set whe_unescape_entity to _whe_named_entity(whe_unescape_bytes, whe_unescape_index, whe_unescape_entity_map)
                    end
                end
                if whe_unescape_entity is nothing then
                    append("whe_unescape_output", 38)
                    set whe_unescape_index to whe_unescape_index + 1
                else
                    for each whe_unescape_value_byte in bytes.from_text(whe_unescape_entity.value)
                        append("whe_unescape_output", whe_unescape_value_byte)
                    end
                    set whe_unescape_index to whe_unescape_entity.stop
                end
            end
        end
        give back bytes.text(whe_unescape_output)
    end

    to _whe_valid_tag_name(name)
        if name is "" then
            give back no
        end
        set whe_tag_first to text.slice(name, 0, 1)
        if text.index_of("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ", whe_tag_first) is nothing then
            give back no
        end
        set whe_tag_index to 0
        while whe_tag_index < length(name)
            set whe_tag_character to text.slice(name, whe_tag_index, 1)
            if text.index_of("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789:_-", whe_tag_character) is nothing then
                give back no
            end
            set whe_tag_index to whe_tag_index + 1
        end
        give back yes
    end

    to _whe_valid_attr_name(name)
        if name is "" then
            give back no
        end
        set whe_attr_first to text.slice(name, 0, 1)
        if text.index_of("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ_:", whe_attr_first) is nothing then
            give back no
        end
        set whe_attr_index to 0
        while whe_attr_index < length(name)
            set whe_attr_character to text.slice(name, whe_attr_index, 1)
            if text.index_of("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789:_.-", whe_attr_character) is nothing then
                give back no
            end
            set whe_attr_index to whe_attr_index + 1
        end
        give back yes
    end

    to _whe_is_void(tag_name)
        set whe_void_name to lowercase(tag_name)
        for each whe_void_item in WHE_VOID_TAGS
            if whe_void_name is whe_void_item then
                give back yes
            end
        end
        give back no
    end

    to _whe_attr_add(items, entry)
        if length(items) >= WHE_MAX_ATTRS then
            _whe_fail("attribute count exceeds the maximum of " + to_text(WHE_MAX_ATTRS))
        end
        append("items", entry)
        give back items
    end

    to _whe_attr_entries(attrs)
        set whe_attrs_result to []
        if attrs is nothing then
            give back whe_attrs_result
        end
        if is_text(attrs) then
            give back _whe_attr_add(whe_attrs_result, {name: attrs, value: yes})
        end
        if is_record(attrs) then
            for each whe_attrs_key in keys(attrs)
                set whe_attrs_result to _whe_attr_add(whe_attrs_result, {name: whe_attrs_key, value: collections.field(attrs, whe_attrs_key)})
            end
            give back whe_attrs_result
        end
        if is_list(attrs) then
            for each whe_attrs_item in attrs
                if is_record(whe_attrs_item) then
                    if _whe_has_field(whe_attrs_item, "key") then
                        set whe_attrs_result to _whe_attr_add(whe_attrs_result, {name: collections.field(whe_attrs_item, "key"), value: _whe_field(whe_attrs_item, "value", yes)})
                    else if _whe_has_field(whe_attrs_item, "name") then
                        set whe_attrs_result to _whe_attr_add(whe_attrs_result, {name: collections.field(whe_attrs_item, "name"), value: _whe_field(whe_attrs_item, "value", yes)})
                    end
                else if is_list(whe_attrs_item) then
                    if length(whe_attrs_item) >= 2 then
                        set whe_attrs_result to _whe_attr_add(whe_attrs_result, {name: whe_attrs_item[0], value: whe_attrs_item[1]})
                    end
                else if is_text(whe_attrs_item) then
                    set whe_attrs_result to _whe_attr_add(whe_attrs_result, {name: whe_attrs_item, value: yes})
                end
            end
            give back whe_attrs_result
        end
        _whe_fail("attributes must be a record, a list, text, or nothing")
        give back whe_attrs_result
    end

    to _whe_attr_key(name)
        if not is_text(name) then
            set whe_attr_key_name to to_text(name)
        else
            set whe_attr_key_name to trim(name)
        end
        if length(whe_attr_key_name) > WHE_MAX_ATTR_NAME then
            give back nothing
        end
        set whe_attr_key_name to text.replace(whe_attr_key_name, "_", "-")
        if not _whe_valid_attr_name(whe_attr_key_name) then
            give back nothing
        end
        give back lowercase(whe_attr_key_name)
    end

    to _whe_attr_text(name, value)
        if not is_text(name) then
            set whe_attr_name to to_text(name)
        else
            set whe_attr_name to trim(name)
        end
        if length(whe_attr_name) > WHE_MAX_ATTR_NAME then
            give back ""
        end
        set whe_attr_name to text.replace(whe_attr_name, "_", "-")
        if not _whe_valid_attr_name(whe_attr_name) then
            give back ""
        end
        if value is nothing or value is no then
            give back ""
        end
        if value is yes then
            give back " " + whe_attr_name
        end
        if is_list(value) then
            set whe_attr_parts to []
            for each whe_attr_item in value
                set whe_attr_parts to push(whe_attr_parts, _whe_text(whe_attr_item, "attribute item"))
            end
            set whe_attr_value to text.join(whe_attr_parts, " ")
        else
            set whe_attr_value to _whe_text(value, "attribute value")
        end
        give back " " + whe_attr_name + "=\"" + _whe_escape(whe_attr_value, yes, yes) + "\""
    end

    to _whe_looks_like_options(value)
        if not is_record(value) then
            give back no
        end
        for each whe_look_key in keys(value)
            for each whe_option_key in WHE_OPTION_KEYS
                if whe_look_key is whe_option_key then
                    give back yes
                end
            end
        end
        give back no
    end

    to _whe_is_ascii_letter_byte(byte)
        if byte >= 65 and byte <= 90 then
            give back yes
        end
        if byte >= 97 and byte <= 122 then
            give back yes
        end
        give back no
    end

    to _whe_is_tag_name_byte(byte)
        if _whe_is_ascii_letter_byte(byte) then
            give back yes
        end
        if byte >= 48 and byte <= 57 then
            give back yes
        end
        if byte is 58 or byte is 95 or byte is 45 then
            give back yes
        end
        give back no
    end

    to _whe_is_space_byte(byte)
        if byte is 32 or byte is 9 or byte is 10 or byte is 13 or byte is 12 then
            give back yes
        end
        give back no
    end

    to _whe_lower_ascii_byte(byte)
        if byte >= 65 and byte <= 90 then
            give back byte + 32
        end
        give back byte
    end

    to _whe_matches_at(source_bytes, index, needle)
        set whe_matches_needle to bytes.from_text(needle)
        set whe_matches_total to length(source_bytes)
        set whe_matches_length to length(whe_matches_needle)
        if index < 0 or index + whe_matches_length > whe_matches_total then
            give back no
        end
        set whe_matches_index to 0
        while whe_matches_index < whe_matches_length
            if source_bytes[index + whe_matches_index] is not whe_matches_needle[whe_matches_index] then
                give back no
            end
            set whe_matches_index to whe_matches_index + 1
        end
        give back yes
    end

    to _whe_find_sequence(source_bytes, start, needle)
        set whe_seq_needle to bytes.from_text(needle)
        set whe_seq_length to length(whe_seq_needle)
        set whe_seq_total to length(source_bytes)
        if whe_seq_length is 0 then
            give back start
        end
        set whe_seq_index to start
        while whe_seq_index + whe_seq_length <= whe_seq_total
            set whe_seq_matched to yes
            set whe_seq_offset to 0
            while whe_seq_offset < whe_seq_length and whe_seq_matched
                if source_bytes[whe_seq_index + whe_seq_offset] is not whe_seq_needle[whe_seq_offset] then
                    set whe_seq_matched to no
                else
                    set whe_seq_offset to whe_seq_offset + 1
                end
            end
            if whe_seq_matched then
                give back whe_seq_index
            end
            set whe_seq_index to whe_seq_index + 1
        end
        give back nothing
    end

    to _whe_starts_tag(source_bytes, index)
        set whe_starts_total to length(source_bytes)
        if index + 1 >= whe_starts_total then
            give back no
        end
        set whe_starts_next to source_bytes[index + 1]
        if _whe_is_ascii_letter_byte(whe_starts_next) then
            give back yes
        end
        if whe_starts_next is 47 then
            if index + 2 < whe_starts_total then
                if _whe_is_ascii_letter_byte(source_bytes[index + 2]) then
                    give back yes
                end
            end
        end
        give back no
    end

    to _whe_find_tag_end(source_bytes, index)
        set whe_end_total to length(source_bytes)
        set whe_end_index to index + 1
        set whe_end_state to 8
        if whe_end_index < whe_end_total then
            if source_bytes[whe_end_index] is 47 then
                set whe_end_index to whe_end_index + 1
            end
        end
        while whe_end_index < whe_end_total
            set whe_end_byte to source_bytes[whe_end_index]
            if whe_end_state is 8 then
                if _whe_is_space_byte(whe_end_byte) then
                    set whe_end_state to 0
                else if whe_end_byte is 47 then
                    set whe_end_state to 7
                else if whe_end_byte is 62 then
                    give back whe_end_index
                end
            else if whe_end_state is 7 then
                if whe_end_byte is 62 then
                    give back whe_end_index
                else
                    set whe_end_state to 0
                    set whe_end_index to whe_end_index - 1
                end
            else if whe_end_state is 0 then
                if whe_end_byte is 62 then
                    give back whe_end_index
                else if whe_end_byte is 47 then
                    set whe_end_state to 7
                else if not _whe_is_space_byte(whe_end_byte) then
                    set whe_end_state to 1
                end
            else if whe_end_state is 1 then
                if whe_end_byte is 62 then
                    give back whe_end_index
                else if whe_end_byte is 47 then
                    set whe_end_state to 7
                else if whe_end_byte is 61 then
                    set whe_end_state to 3
                else if _whe_is_space_byte(whe_end_byte) then
                    set whe_end_state to 2
                end
            else if whe_end_state is 2 then
                if whe_end_byte is 62 then
                    give back whe_end_index
                else if whe_end_byte is 47 then
                    set whe_end_state to 7
                else if whe_end_byte is 61 then
                    set whe_end_state to 3
                else if not _whe_is_space_byte(whe_end_byte) then
                    set whe_end_state to 1
                end
            else if whe_end_state is 3 then
                if whe_end_byte is 62 then
                    give back whe_end_index
                else if whe_end_byte is 34 then
                    set whe_end_state to 4
                else if whe_end_byte is 39 then
                    set whe_end_state to 5
                else if not _whe_is_space_byte(whe_end_byte) then
                    set whe_end_state to 6
                end
            else if whe_end_state is 4 then
                if whe_end_byte is 34 then
                    set whe_end_state to 0
                end
            else if whe_end_state is 5 then
                if whe_end_byte is 39 then
                    set whe_end_state to 0
                end
            else if whe_end_state is 6 then
                if whe_end_byte is 62 then
                    give back whe_end_index
                else if _whe_is_space_byte(whe_end_byte) then
                    set whe_end_state to 0
                end
            end
            set whe_end_index to whe_end_index + 1
        end
        give back nothing
    end

    to _whe_find_declaration_end(source_bytes, index)
        set whe_decl_total to length(source_bytes)
        set whe_decl_index to index + 1
        set whe_decl_quote to nothing
        while whe_decl_index < whe_decl_total
            set whe_decl_byte to source_bytes[whe_decl_index]
            if whe_decl_quote is not nothing then
                if whe_decl_byte is whe_decl_quote then
                    set whe_decl_quote to nothing
                end
            else if whe_decl_byte is 34 or whe_decl_byte is 39 then
                set whe_decl_quote to whe_decl_byte
            else if whe_decl_byte is 62 then
                give back whe_decl_index
            end
            set whe_decl_index to whe_decl_index + 1
        end
        give back nothing
    end

    to _whe_tag_name(source_bytes, index)
        set whe_tag_total to length(source_bytes)
        set whe_tag_index to index + 1
        if whe_tag_index < whe_tag_total then
            if source_bytes[whe_tag_index] is 47 then
                set whe_tag_index to whe_tag_index + 1
            end
        end
        set whe_tag_parts to []
        while whe_tag_index < whe_tag_total
            set whe_tag_byte to source_bytes[whe_tag_index]
            if not _whe_is_tag_name_byte(whe_tag_byte) then
                break
            end
            append("whe_tag_parts", whe_tag_byte)
            set whe_tag_index to whe_tag_index + 1
        end
        give back bytes.text(whe_tag_parts)
    end

    to _whe_is_raw_close_boundary_byte(byte)
        if byte is 62 or byte is 47 then
            give back yes
        end
        if _whe_is_space_byte(byte) then
            give back yes
        end
        give back no
    end

    to _whe_find_raw_close_start(source_bytes, start, tag_name)
        set whe_rcs_needle to bytes.from_text("</" + lowercase(tag_name))
        set whe_rcs_length to length(whe_rcs_needle)
        set whe_rcs_total to length(source_bytes)
        set whe_rcs_index to start
        while whe_rcs_index + whe_rcs_length <= whe_rcs_total
            set whe_rcs_matched to yes
            set whe_rcs_offset to 0
            while whe_rcs_offset < whe_rcs_length and whe_rcs_matched
                if _whe_lower_ascii_byte(source_bytes[whe_rcs_index + whe_rcs_offset]) is not whe_rcs_needle[whe_rcs_offset] then
                    set whe_rcs_matched to no
                else
                    set whe_rcs_offset to whe_rcs_offset + 1
                end
            end
            if whe_rcs_matched then
                set whe_rcs_after to whe_rcs_index + whe_rcs_length
                if whe_rcs_after < whe_rcs_total then
                    if _whe_is_raw_close_boundary_byte(source_bytes[whe_rcs_after]) then
                        give back whe_rcs_index
                    end
                end
            end
            set whe_rcs_index to whe_rcs_index + 1
        end
        give back nothing
    end

    to _whe_find_raw_close(source_bytes, start, tag_name)
        set whe_raw_close_start to _whe_find_raw_close_start(source_bytes, start, tag_name)
        if whe_raw_close_start is nothing then
            give back nothing
        end
        set whe_raw_end to _whe_find_tag_end(source_bytes, whe_raw_close_start)
        if whe_raw_end is nothing then
            give back length(source_bytes)
        end
        give back whe_raw_end + 1
    end

    to render_tag(name, attrs, content, options)
        set whe_render_name to trim(_whe_text(name, "tag name"))
        if not _whe_valid_tag_name(whe_render_name) then
            _whe_fail("invalid tag name '" + whe_render_name + "'")
        end
        set whe_render_options to options
        if _whe_looks_like_options(content) then
            if whe_render_options is nothing then
                set whe_render_options to content
            end
            set content to _whe_field(content, "content", _whe_field(content, "body", _whe_field(content, "text", nothing)))
        end
        if content is nothing then
            set content to _whe_option(whe_render_options, ["content", "body", "text"], nothing)
        end
        set whe_render_attrs to ""
        set whe_render_seen_attrs to collections.defaultdict(no)
        for each whe_render_entry in _whe_attr_entries(attrs)
            set whe_render_attr_key to _whe_attr_key(whe_render_entry.name)
            if whe_render_attr_key is not nothing then
                set whe_render_seen_entry to collections.get(whe_render_seen_attrs, whe_render_attr_key)
                if not whe_render_seen_entry.value then
                    set whe_render_seen_attrs to collections.put(whe_render_seen_attrs, whe_render_attr_key, yes)
                    set whe_render_attrs to whe_render_attrs + _whe_attr_text(whe_render_entry.name, whe_render_entry.value)
                end
            end
        end
        set whe_render_self_close to _whe_is_yes(_whe_option(whe_render_options, ["self_closing", "self_close", "selfclosing", "void"], no))
        if _whe_is_void(whe_render_name) then
            if whe_render_self_close then
                give back "<" + whe_render_name + whe_render_attrs + " />"
            end
            give back "<" + whe_render_name + whe_render_attrs + ">"
        end
        if whe_render_self_close then
            give back "<" + whe_render_name + whe_render_attrs + " />"
        end
        if content is nothing then
            give back "<" + whe_render_name + whe_render_attrs + "></" + whe_render_name + ">"
        end
        set whe_render_escape to _whe_option(whe_render_options, ["escape_content", "escape", "escaped"], yes)
        if _whe_has_field(whe_render_options, "raw") then
            if _whe_is_yes(collections.field(whe_render_options, "raw")) then
                set whe_render_escape to no
            else
                set whe_render_escape to yes
            end
        end
        if _whe_is_yes(whe_render_escape) then
            set whe_render_body to _whe_escape(content, no, yes)
        else
            set whe_render_body to _whe_text(content, "tag content")
        end
        give back "<" + whe_render_name + whe_render_attrs + ">" + whe_render_body + "</" + whe_render_name + ">"
    end

    to _whe_strip_segment_text(parts, decode)
        set whe_strip_segment_value to bytes.text(parts)
        if decode then
            give back unescape_html(whe_strip_segment_value, nothing)
        end
        give back whe_strip_segment_value
    end

    to strip_tags(value, options)
        set whe_strip_text to _whe_text(value, "strip_tags input")
        set whe_strip_source to bytes.from_text(whe_strip_text)
        set whe_strip_total to length(whe_strip_source)
        set whe_strip_outputs to []
        set whe_strip_segment to []
        set whe_strip_decode to _whe_is_yes(_whe_option(options, ["decode_entities", "decode", "unescape"], yes))
        set whe_strip_index to 0
        while whe_strip_index < whe_strip_total
            set whe_strip_byte to whe_strip_source[whe_strip_index]
            if whe_strip_byte is not 60 then
                append("whe_strip_segment", whe_strip_byte)
                set whe_strip_index to whe_strip_index + 1
            else
                if length(whe_strip_segment) > 0 then
                    set whe_strip_outputs to push(whe_strip_outputs, _whe_strip_segment_text(whe_strip_segment, whe_strip_decode))
                    set whe_strip_segment to []
                end
                if _whe_matches_at(whe_strip_source, whe_strip_index, "<!--") then
                    set whe_strip_after_open to whe_strip_index + 4
                    if _whe_matches_at(whe_strip_source, whe_strip_after_open, ">") then
                        set whe_strip_index to whe_strip_after_open + 1
                    else if _whe_matches_at(whe_strip_source, whe_strip_after_open, "->") then
                        set whe_strip_index to whe_strip_after_open + 2
                    else
                        set whe_strip_close to _whe_find_sequence(whe_strip_source, whe_strip_after_open, "-->")
                        set whe_strip_bang_close to _whe_find_sequence(whe_strip_source, whe_strip_after_open, "--!>")
                        set whe_strip_close_length to 3
                        if whe_strip_bang_close is not nothing then
                            if whe_strip_close is nothing then
                                set whe_strip_close to whe_strip_bang_close
                                set whe_strip_close_length to 4
                            else if whe_strip_bang_close < whe_strip_close then
                                set whe_strip_close to whe_strip_bang_close
                                set whe_strip_close_length to 4
                            end
                        end
                        if whe_strip_close is nothing then
                            set whe_strip_index to whe_strip_total
                        else
                            set whe_strip_index to whe_strip_close + whe_strip_close_length
                        end
                    end
                else if _whe_matches_at(whe_strip_source, whe_strip_index, "<![CDATA[") then
                    set whe_strip_close to _whe_find_sequence(whe_strip_source, whe_strip_index + 9, "]]>")
                    if whe_strip_close is nothing then
                        set whe_strip_index to whe_strip_total
                    else
                        set whe_strip_index to whe_strip_close + 3
                    end
                else if _whe_matches_at(whe_strip_source, whe_strip_index, "<!") or _whe_matches_at(whe_strip_source, whe_strip_index, "<?") then
                    set whe_strip_close to _whe_find_declaration_end(whe_strip_source, whe_strip_index)
                    if whe_strip_close is nothing then
                        set whe_strip_index to whe_strip_total
                    else
                        set whe_strip_index to whe_strip_close + 1
                    end
                else if _whe_starts_tag(whe_strip_source, whe_strip_index) then
                    set whe_strip_tag_name to _whe_tag_name(whe_strip_source, whe_strip_index)
                    set whe_strip_is_closing to _whe_matches_at(whe_strip_source, whe_strip_index, "</")
                    set whe_strip_close to _whe_find_tag_end(whe_strip_source, whe_strip_index)
                    if whe_strip_close is nothing then
                        set whe_strip_index to whe_strip_total
                    else
                        set whe_strip_index to whe_strip_close + 1
                        set whe_strip_lower_name to lowercase(whe_strip_tag_name)
                        if whe_strip_is_closing is no then
                            if whe_strip_lower_name is "script" or whe_strip_lower_name is "style" then
                                set whe_strip_raw_end to _whe_find_raw_close(whe_strip_source, whe_strip_index, whe_strip_tag_name)
                                if whe_strip_raw_end is nothing then
                                    set whe_strip_index to whe_strip_total
                                else
                                    set whe_strip_index to whe_strip_raw_end
                                end
                            else if whe_strip_lower_name is "textarea" or whe_strip_lower_name is "title" then
                                set whe_strip_raw_start to _whe_find_raw_close_start(whe_strip_source, whe_strip_index, whe_strip_tag_name)
                                if whe_strip_raw_start is nothing then
                                    set whe_strip_copy_index to whe_strip_index
                                    while whe_strip_copy_index < whe_strip_total
                                        append("whe_strip_segment", whe_strip_source[whe_strip_copy_index])
                                        set whe_strip_copy_index to whe_strip_copy_index + 1
                                    end
                                    set whe_strip_index to whe_strip_total
                                else
                                    set whe_strip_copy_index to whe_strip_index
                                    while whe_strip_copy_index < whe_strip_raw_start
                                        append("whe_strip_segment", whe_strip_source[whe_strip_copy_index])
                                        set whe_strip_copy_index to whe_strip_copy_index + 1
                                    end
                                    if length(whe_strip_segment) > 0 then
                                        set whe_strip_outputs to push(whe_strip_outputs, _whe_strip_segment_text(whe_strip_segment, whe_strip_decode))
                                        set whe_strip_segment to []
                                    end
                                    set whe_strip_raw_end to _whe_find_tag_end(whe_strip_source, whe_strip_raw_start)
                                    if whe_strip_raw_end is nothing then
                                        set whe_strip_index to whe_strip_total
                                    else
                                        set whe_strip_index to whe_strip_raw_end + 1
                                    end
                                end
                            end
                        end
                    end
                else
                    append("whe_strip_segment", 60)
                    set whe_strip_index to whe_strip_index + 1
                end
            end
        end
        if length(whe_strip_segment) > 0 then
            set whe_strip_outputs to push(whe_strip_outputs, _whe_strip_segment_text(whe_strip_segment, whe_strip_decode))
        end
        give back text.join(whe_strip_outputs, "")
    end

    export escape_html, unescape_html, escape_attr, render_tag, strip_tags
end

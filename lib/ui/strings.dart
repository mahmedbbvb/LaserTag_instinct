/// Text in Egyptian Arabic for everything a player reads, with the English the
/// debug panel uses kept separate.
///
/// Arabic is the game's voice; the debug readout stays in English because it is
/// technical and the numbers have to line up.
class Ar {
  static const String appName = 'ليزر تاج';
  static const String tagline = 'موبايلين. أوضة واحدة. من غير نت.';

  // Home
  static const String host = 'اعمل غرفة';
  static const String join = 'ادخل غرفة';
  static const String howItWorks = 'إزاي الجولة بتمشي';
  static const String rule1 = 'موبايل يفتح غرفة، والباقي يدخلوا بنفس كود الغرفة على نفس الواي فاي.';
  static const String rule2 = 'امسك الموبايل في مستوى صدرك والكاميرا على اللاعب اللي قدامك.';
  static const String rule3 = 'حط علامة التصويب على جسمه ودوس FIRE.';
  static const String rule4 = 'أول واحد يكسب جولتين ياخد الماتش. خد بالك من اللي حواليك وانت بتتحرك.';
  static const String help = 'مساعدة';
  static const String yourName = 'اسمك';
  static const String yourNameHint = 'اكتب اسمك، هيظهر للي بيلعب معاك';
  static const String defaultPlayer = 'لاعب';

  // Lobby
  static const String roomCode = 'كود الغرفة';
  static const String freeForAll = 'الكل ضد الكل';
  static const String waitingForPlayers = 'مستنيين لاعبين';
  static const String ready = 'جاهز';
  static const String notReady = 'مستعد؟';
  static const String hostLabel = 'المضيف';
  static const String standby = 'منتظر';
  static const String inviteSlot = 'مكان فاضي';
  static const String startMatch = 'ابدأ الماتش';
  static const String waitingHost = 'مستني المضيف يبدأ';
  static const String chooseWeapon = 'اختار سلاحك';
  static const String codeHint = 'الكود اللي على شاشة المضيف';
  static const String roomsOnWifi = 'غرف على نفس الواي فاي';
  static const String lookingForRooms = 'بندور على غرف... خلي الشاشة مفتوحة.';
  static const String typeAddress = 'اكتب العنوان بنفسك';
  static const String connect = 'اتوصل';
  static const String leave = 'خروج';
  static const String joinTitle = 'ادخل غرفة';
  static const String connecting = 'بنتوصل...';
  static const String enterCode = 'اكتب الكود اللي على شاشة المضيف.';
  static const String enterAddress = 'اكتب العنوان اللي على شاشة المضيف.';
  static const String couldNotReach = 'مش قادرين نوصل للغرفة دي.';
  static const String connectedToHost = 'متصل بالمضيف';
  static const String connectionLost = 'الاتصال اتقطع';
  static const String safety = 'خد بالك وانت بتتحرك في المكان، وابقوا بعيد عن أي حاجة ممكن تتخبط.';

  // Game
  static const String fire = 'ضرب';
  static const String aim = 'تصويب';
  static const String target = 'الهدف';
  static const String reloading = 'بيملا';
  static const String tagged = 'اتضربت';
  static const String youTagged = 'أنت اللي ضربت';
  static const String roundWon = 'كسبت الجولة';
  static const String roundLost = 'خسرت الجولة';
  static const String matchWon = 'كسبت الماتش';
  static const String matchLost = 'خسرت الماتش';
  static const String nextRound = 'الجولة اللي جاية';
  static const String rematch = 'ماتش تاني';
  static const String noAmmo = 'مفيش رصاص';
  static const String grenade = 'قنبلة';
  static const String waiting = 'استنى';
  static const String leaveTitle = 'تسيب الماتش؟';
  static const String leaveBody = 'لو خرجت دلوقتي الماتش هيقف على الكل.';
  static const String leaveYes = 'أيوة، اخرج';
  static const String leaveNo = 'لأ، كمل';
  static const String you = 'أنت';
  static const String taggedVerb = 'ضرب';

  // Errors and states
  static const String noCamera = 'الكاميرا مش شغالة';
  static const String cameraPermission = 'التطبيق محتاج إذن الكاميرا. افتح إعدادات الموبايل > التطبيقات > ليزر تاج > الأذونات > الكاميرا واسمح.';
  static const String trackingLost = 'مش شايف حد. قرّب شوية أو حسّن النور.';
  static const String linkLost = 'الاتصال بالغرفة اتقطع. اطلع وادخل تاني.';
  static const String wrongCode = 'الكود غلط.';
  static const String roomFull = 'الغرفة كاملة.';
  static const String versionMismatch = 'الموبايلين مش على نفس نسخة التطبيق.';

  // Help screen
  static const String helpTitle = 'مساعدة';
  static const String helpHostTitle = 'إزاي تفتح غرفة';
  static const String helpHostBody =
      'دوس «اعمل غرفة». هيظهر كود من 4 أرقام على الشاشة. قول الكود لأصحابك، وكل واحد يفتح «ادخل غرفة»، يختار الغرفة من القائمة ويكتب الكود.';
  static const String helpJoinTitle = 'لو مش لاقي الغرفة';
  static const String helpJoinBody =
      'اتأكد إن الموبايلات كلها على نفس الواي فاي. لو لسه مش ظاهرة، دوس «اكتب العنوان بنفسك» واكتب العنوان والمنفذ اللي ظاهرين على شاشة المضيف، شكلهم زي 192.168.1.5:47800.';
  static const String helpAimTitle = 'إزاي تضرب';
  static const String helpAimBody =
      'امسك الموبايل في مستوى صدرك والكاميرا على اللاعب اللي قدامك، وخلي جسمه كله في الكادر. لما المربع يظهر على جسمه وعلامة التصويب تبقى جواه، دوس FIRE. الضرب في الراس بياخد دم أكتر.';
  static const String helpWeaponsTitle = 'الأسلحة';
  static const String helpWeaponsBody =
      'المسدس أضعف بس رصاصه كتير. الرشاش الصغير سريع وأضعف. البندقية في النص. القناصة أقوى ضربة بس بطيئة والرصاص قليل.';
  static const String helpTuneTitle = 'لو الضرب مش مظبوط';
  static const String helpTuneBody =
      'لو المربعات مش بتظهر على جسم اللي قدامك: حسّن النور، ابعد خطوة لورا، أو افتح TUNE وقلل «Pose confidence gate». لو الأوضة ضلمة جدًا، شغّل «Colour marker fallback» في نفس الشاشة.';
  static const String helpFairTitle = 'تختار تضرب مين';
  static const String helpFairBody =
      'لما يبقى في الغرفة تلاتة أو أربعة، الموبايل بيشوف إن فيه حد قدامك بس مش بيعرف مين. عشان كده على يمين الشاشة فيه شرايط بأسماء اللاعبين: دوس على اسم اللي بترمي عليه، وضربك هيتحسب عليه. لو مش مختار حد، بيتحسب على أول واحد لسه عايش، والقراية اللي تحت بتقولك TGT auto.';
  static const String helpSafetyTitle = 'خد بالك';
  static const String helpSafetyBody =
      'الجيم ده بيستخدم الكاميرا وانت واقف بتلف في المكان. خد بالك من اللي حواليك، ومتجريش وانت شايف الشاشة.';
}

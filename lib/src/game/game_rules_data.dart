class GameManual {
  const GameManual({
    required this.summary,
    required this.howToPlay,
    this.penalty,
    this.appNotes,
    this.tips,
  });

  /// One-line intro shown in lists.
  final String summary;

  /// Offline / classic flow.
  final String howToPlay;

  /// Who drinks / lose condition.
  final String? penalty;

  /// How this app implements the game (play modes).
  final String? appNotes;

  final String? tips;
}

/// Manuals for every catalog game id.
const gameManualsById = <String, GameManual>{
  'cardDraw': GameManual(
    summary: '미션이 적힌 카드를 뽑아 벌칙을 정하는 게임입니다.',
    howToPlay:
        '1. 라운드마다 참가자 수만큼 카드가 깔립니다.\n'
        '2. 각자 원하는 카드를 고릅니다.\n'
        '3. 시간이 끝나거나 모두 고르면 카드가 공개됩니다.\n'
        '4. 카드에 적힌 미션(벌칙)을 수행합니다.',
    penalty: '공개된 미션 문구대로 해당 참가자가 마십니다.',
    appNotes:
        '설정에서 라운드 수·제한시간·미션 풀을 고른 뒤 시작합니다. '
        '중복 미션 허용 여부를 설정할 수 있습니다.',
    tips: '커스텀 미션을 방에 저장해 두면 다음 게임에도 쓸 수 있습니다.',
  ),
  'roulette': GameManual(
    summary: '룰렛을 돌려 오늘의 술래(당첨자)를 정합니다.',
    howToPlay:
        '1. 게임 선택자가 「돌리기」를 누릅니다.\n'
        '2. 참가자 중 한 명이 무작위로 뽑힙니다.\n'
        '3. 모드에 따라 고정 벌칙 또는 랜덤 미션이 함께 나옵니다.',
    penalty: '당첨된 사람이 표시된 미션(또는 한 잔)을 수행합니다.',
    appNotes:
        '「사람만」모드는 고정 문구 「당첨! 한 잔 마시기」입니다. '
        '「사람+미션」모드는 미션 풀에서 하나를 뽑습니다.',
    tips: '여러 라운드를 설정하면 선택자가 이어서 돌릴 수 있습니다.',
  ),
  'choseong': GameManual(
    summary: '초성을 보고 단어를 맞히는 말하기 게임입니다.',
    howToPlay:
        '1. 화면에 초성(예: ㅅㄱ)이 제시됩니다.\n'
        '2. 제한시간 안에 정답 단어를 입력합니다.\n'
        '3. 시간이 끝나면 정답과 실패한 사람이 공개됩니다.',
    penalty: '정답을 맞히지 못한 참가자 전원이 마십니다.',
    appNotes:
        '오프라인처럼 손가락을 잡는 방식이 아니라, 전원 동시 입력으로 진행합니다. '
        '단어 풀과 커스텀 단어를 설정할 수 있습니다.',
    tips: '정답은 앞뒤 공백만 제거하고 정확히 일치해야 합니다.',
  ),
  'baskin31': GameManual(
    summary: '숫자를 이어 부르다 마지막 숫자를 말한 사람이 지는 게임입니다.',
    howToPlay:
        '1. 0부터 시작해 목표 숫자(기본 31)까지 올라갑니다.\n'
        '2. 자기 턴에 1~N개(설정값)의 숫자를 이어서 말합니다.\n'
        '3. 목표 숫자를 말한 사람이 패배합니다.',
    penalty: '목표 숫자를 말한 사람이 한 잔 마십니다.',
    appNotes: '내 턴에 숫자 버튼을 누르면 현재 값이 증가하고 턴이 넘어갑니다.',
    tips: '목표·한 번에 말할 수 있는 개수는 설정에서 바꿀 수 있습니다.',
  ),
  'upDown': GameManual(
    summary: '숨겨진 숫자를 추측하며 UP/DOWN 힌트를 받는 게임입니다.',
    howToPlay:
        '1. 비밀 숫자가 정해집니다.\n'
        '2. 턴마다 숫자를 말하고 높으면 DOWN, 낮으면 UP 힌트를 받습니다.\n'
        '3. 정답을 맞히면 벌칙 대상이 정해집니다.',
    penalty: '설정에 따라 「맞힌 사람」또는 「양옆 사람」이 마십니다.',
    appNotes: '앱이 비밀 숫자를 정하고 범위를 좁혀 가며 턴제로 진행합니다.',
    tips: '양옆 벌칙은 참가자 순서(입장 순) 기준입니다.',
  ),
  'subway': GameManual(
    summary: '지정한 지하철 노선의 역 이름을 이어 말하는 게임입니다.',
    howToPlay:
        '1. 노선(1호선/2호선)을 고릅니다.\n'
        '2. 자기 턴에 해당 노선 역 이름을 입력합니다.\n'
        '3. 목록에 없거나 이미 나온 역이면 패배합니다.',
    penalty: '잘못된 역을 말한 사람이 마십니다.',
    appNotes: '앱에 준비된 역 목록과만 대조합니다. 대소문자는 구분하지 않습니다.',
    tips: '설정 화면에서 유효 역 개수를 확인할 수 있습니다.',
  ),
  'sonByeongHo': GameManual(
    summary: '조건을 말하고 해당되면 손가락을 접는 대화형 게임입니다.',
    howToPlay:
        '1. 모두 손가락 5개에서 시작합니다.\n'
        '2. 자기 턴에 조건(예: 안경 쓴 사람)을 말합니다.\n'
        '3. 해당되는 사람은 손가락을 접습니다.\n'
        '4. 먼저 0이 된 사람이 패배합니다.',
    penalty: '손가락이 0이 된 사람이 마십니다.',
    appNotes:
        '조건은 텍스트로 남기고, 각자가 「해당됨(접기)」버튼으로 스스로 접습니다.',
    tips: '조건은 재미있지만 너무 애매하지 않게 말해 주세요.',
  ),
  'kingsCup': GameManual(
    summary: '트럼프를 뽑을 때마다 룰을 수행하고, 네 번째 K가 마십니다.',
    howToPlay:
        '1. 자기 턴에 카드를 한 장 뽑습니다.\n'
        '2. 카드 숫자에 맞는 룰을 수행합니다.\n'
        '3. K를 뽑을 때마다 킹스컵에 술을 따릅니다.\n'
        '4. 네 번째 K를 뽑은 사람이 킹스컵을 마십니다.',
    penalty: '네 번째 K를 뽑은 사람이 마십니다.',
    appNotes:
        '앱 카드 룰: A 물폭포 · 2 지정 마시기 · 3 나 마시기 · 4 바닥 터치 · '
        '5 남자 · 6 여자 · 7 하늘 · 8 메이트 · 9 운율 · 10 카테고리 · '
        'J 규칙 만들기 · Q 질문 · K 킹스컵에 따르기',
    tips: '덱이 비면 자동으로 다시 섞습니다.',
  ),
  'djChain': GameManual(
    summary: '같은 가수의 노래를 겹치지 않게 이어 가는 게임입니다.',
    howToPlay:
        '1. 가수 이름을 정합니다.\n'
        '2. 자기 턴에 그 가수의 곡 제목(또는 한 구절)을 말합니다.\n'
        '3. 이미 나온 곡을 말하면 패배합니다.',
    penalty: '중복 곡을 낸 사람이 마십니다.',
    appNotes: '텍스트로 제출하며, 가사는 검증하지 않고 제목 중복만 검사합니다.',
    tips: '띄어쓰기만 다른 경우도 같은 곡으로 볼 수 있으니 통일해 적으세요.',
  ),
  'cardUpDown': GameManual(
    summary: '다음 카드가 더 클지(Up) 작을지(Down) 맞히는 게임입니다.',
    howToPlay:
        '1. 기준 카드가 공개됩니다.\n'
        '2. Up 또는 Down을 고릅니다.\n'
        '3. 다음 카드가 공개되고, 틀리면 즉시 패배합니다.',
    penalty: '틀린 사람이 마십니다.',
    appNotes: '맞히면 기준 카드가 바뀌고 다음 사람 턴으로 넘어갑니다.',
    tips: '같은 숫자는 나오지 않도록 처리됩니다.',
  ),
  'nunchi': GameManual(
    summary: '눈치로 숫자를 외치며, 마지막까지 남은 사람이 지는 게임입니다.',
    howToPlay:
        '눈치를 보며 1부터 순서대로 숫자를 외치며 일어납니다. '
        '동시에 숫자를 외치거나 마지막까지 남은 사람이 패배합니다.',
    penalty: '마지막까지 외치지 못한 사람이 마십니다.',
    appNotes:
        '누구나 「외치기」로 다음 숫자를 가져갈 수 있습니다. '
        '한 번 외친 사람은 다시 외칠 수 없고, 한 명만 남으면 그 사람이 패배합니다.',
    tips: '너무 서두르지 말고 눈치를 보세요.',
  ),
  'strawberry': GameManual(
    summary: '정해진 횟수만큼 「딸기」를 누르는 순발력 게임입니다.',
    howToPlay:
        '8박자 리듬에 맞춰 "딸기", "딸기 딸기"처럼 지정 횟수만큼 외칩니다. '
        '박자를 놓치거나 횟수를 틀리면 패배합니다.',
    penalty: '횟수를 틀린 사람이 마십니다.',
    appNotes:
        '자기 턴에 「딸기」를 목표 횟수만큼 누른 뒤 「완료」합니다. '
        '횟수가 다르면 패배하고, 맞히면 다음 사람·다음 단계로 넘어갑니다.',
    tips: '목표 횟수는 1부터 시작해 최대 8까지 올라갑니다.',
  ),
  'hongsam': GameManual(
    summary: '두 명을 지목하고, 지목받은 사람이 순서대로 반응하는 게임입니다.',
    howToPlay:
        '"아~ 싸 홍삼 에브리바디 홍삼!" 구호 후 두 명을 지목하고, '
        '지목받은 사람들은 "아 싸 너!", "아 싸 나!" 등으로 이어 갑니다. '
        '박자가 꼬이거나 반응이 늦으면 패배합니다.',
    penalty: '잘못된 사람이 반응하면 그 사람이 마십니다.',
    appNotes:
        '자기 턴에 서로 다른 두 명을 고릅니다. '
        '지목된 순서대로 「응답」을 눌러야 하고, 잘못된 사람이 누르면 패배합니다.',
    tips: '두 번째 응답자가 다음 지목자가 됩니다.',
  ),
  'cleopatra': GameManual(
    summary: '구호를 외치며 점점 더 높은 음을 내는 게임입니다.',
    howToPlay:
        '"안녕 안녕 나를 소개하지…" 구호를 외치며, '
        '뒷사람으로 갈수록 음을 점점 높여 부릅니다.',
    penalty: '음을 이어가지 못한 사람이 마십니다.',
    tips: '앱에서는 규칙만 안내합니다. 자리에서 오프라인으로 진행하세요.',
  ),
  'mandu': GameManual(
    summary: '손가락 만두 숫자로 합을 맞추며 빠져나가는 게임입니다.',
    howToPlay:
        '손으로 만두 모양(0, 5, 10, 15…)을 만들며 숫자를 외칩니다. '
        '펼친 손가락 합과 외친 숫자가 같으면 성공(탈락)하고, '
        '끝까지 남는 사람이 마십니다.',
    penalty: '끝까지 남은 사람이 마십니다.',
    appNotes:
        '자기 턴에 0/5/10/15를 고르면 합계에 더해집니다. '
        '합이 10의 배수가 되면 그 플레이어는 성공으로 빠지고, '
        '마지막 한 명이 패배합니다.',
    tips: '합계가 화면에 표시됩니다.',
  ),
  'attendance': GameManual(
    summary: '지목과 이름을 엇갈리게 불러 집중력을 겨루는 게임입니다.',
    howToPlay:
        '지목은 A를 하면서 이름은 B를 부릅니다. '
        '이름을 불린 B가 C를 지목하며 D의 이름을 부르는 식으로 이어집니다. '
        '자기 진짜 이름이 불렸을 때 대답하지 못하면 패배합니다.',
    penalty: '지목과 이름을 같은 사람으로 고르면 패배합니다.',
    appNotes:
        '자기 턴에 「지목」과 「이름」을 서로 다른 참가자로 고릅니다. '
        '이름이 불린 사람은 「응답」을 누를 수 있습니다.',
    tips: '지목과 이름이 같으면 즉시 패배합니다.',
  ),
  'bunny': GameManual(
    summary: '바니바니로 지목하고, 양옆이 당근당근으로 반응하는 게임입니다.',
    howToPlay:
        '주최자가 "바니바니"를 외치며 다른 사람을 지목합니다. '
        '지목당한 사람은 똑같이 하고, 양옆은 "당근당근"을 외칩니다.',
    penalty: '잘못된 사람이 당근을 누르거나 자신을 지목하면 패배합니다.',
    appNotes:
        '자기 턴에 다른 사람을 지목하면, 그 사람의 양옆이 「당근당근」을 눌러야 합니다. '
        '둘 다 누르면 다음 턴으로 넘어갑니다.',
    tips: '참가자가 3명 이상일 때 더 재미있습니다.',
  ),
  'apartment': GameManual(
    summary: '손을 쌓아 올린 뒤 지정 층수에 걸린 사람이 마시는 게임입니다.',
    howToPlay:
        '손을 가운데로 모은 뒤 술래가 층수(예: 15층)를 외칩니다. '
        '맨 아래부터 손을 쌓아 올리고, 그 층수에 걸린 손이 마십니다.',
    penalty: '지정 층수에 걸린 손의 주인이 마십니다.',
    appNotes:
        '설정에서 목표 층수를 고른 뒤, 턴마다 「손 올리기」로 층을 쌓습니다. '
        '목표 층에 손이 올라간 사람이 패배합니다.',
    tips: '층수는 5/7/10/15 중에서 고를 수 있습니다.',
  ),
  'gameOfDeath': GameManual(
    summary: '손가락 지목을 따라가며 숫자에 걸린 사람이 마시는 게임입니다.',
    howToPlay:
        '구호에 맞춰 아무나 손가락으로 지목합니다. '
        '술래가 숫자를 외친 뒤 지목을 따라 세어 마지막에 걸린 사람이 마십니다.',
    penalty: '마지막 숫자에 걸린 사람이 마십니다.',
    appNotes:
        '각자 지목 대상을 고른 뒤, 숫자가 정해지면 지목 연쇄를 따라 술래를 정합니다. '
        '숫자는 본인 손가락에서부터 셉니다.',
    tips: '전원 지목이 끝나면 「결과 보기」로 확인할 수 있습니다.',
  ),
  'catchMouse': GameManual(
    summary: '「잡았다/놓쳤다」횟수를 맞추는 리듬 게임입니다.',
    howToPlay:
        '구호 후 술래가 숫자를 외칩니다. '
        '순서대로 "잡았다!" 또는 "놓쳤다!"를 외치고, '
        '잡은 횟수가 술래 숫자와 같으면 "야옹!"을 외칩니다.',
    penalty: '목표 횟수에 맞춰 「잡았다」를 외친 사람이 마십니다.',
    appNotes:
        '자기 턴에 「잡았다」 또는 「놓쳤다」를 선택합니다. '
        '잡은 횟수가 목표에 도달하면 해당 플레이어가 패배합니다.',
    tips: '화면에 현재 잡은 횟수와 턴이 표시됩니다.',
  ),
  'fruitChain': GameManual(
    summary: '과일 이름을 겹치지 않게 이어 붙이는 게임입니다.',
    howToPlay:
        '"딸기" → "딸기 당근" → "딸기 당근 수박"처럼 단어를 늘립니다. '
        '박자나 순서를 틀리면 패배합니다.',
    penalty: '잘못된 단어를 낸 사람이 마십니다.',
    appNotes:
        '자기 턴에 다음 과일 단어 하나만 입력합니다. '
        '기본 과일 목록에 있고 아직 안 쓴 단어만 인정됩니다.',
    tips: '화면에 지금까지의 체인이 표시됩니다.',
  ),
  'bottleCap': GameManual(
    summary: '소주 병뚜껑 꼬리를 쳐 떼는 소규모 도구 게임입니다.',
    howToPlay:
        '병뚜껑 꼬리를 꼬아 두고 순서대로 손가락으로 칩니다. '
        '꼬리가 떨어지면 양옆 또는 본인이 마십니다.',
    penalty: '꼬리를 떨어뜨린 쪽 규칙(양옆/본인)에 따라 마십니다.',
    tips: '앱에서는 규칙만 안내합니다. 병뚜껑이 필요합니다.',
  ),
  'yiSunShin': GameManual(
    summary: '동전으로 잔을 채우다 마지막에 앞면이 나온 사람이 마시는 게임입니다.',
    howToPlay:
        '동전을 던져 앞면이면 잔에 따르고, 뒷면이면 다음 사람에게 넘깁니다. '
        '잔이 가득 찬 뒤 앞면이 나오면 그 사람이 마십니다.',
    penalty: '잔이 가득 찬 상태에서 앞면이 나온 사람이 마십니다.',
    appNotes:
        '「동전 던지기」로 앞면/뒷면을 정합니다. '
        '앞면이면 잔이 차고 같은 사람이 계속, 뒷면이면 다음 턴입니다. '
        '목표 잔량에 도달한 앞면이 나오면 패배합니다.',
    tips: '설정에서 잔을 채우는 횟수(3/5/7)를 고를 수 있습니다.',
  ),
};

GameManual? gameManualFor(String gameId) => gameManualsById[gameId];

/// Flat text for simple callers / tests.
String? gameRulesFor(String gameId) {
  final manual = gameManualFor(gameId);
  if (manual == null) return null;
  final buffer = StringBuffer(manual.howToPlay);
  if (manual.penalty != null) {
    buffer
      ..writeln()
      ..writeln()
      ..writeln('벌칙')
      ..write(manual.penalty);
  }
  if (manual.appNotes != null) {
    buffer
      ..writeln()
      ..writeln()
      ..writeln('앱에서')
      ..write(manual.appNotes);
  }
  return buffer.toString();
}

String gameSummaryFor(String gameId) =>
    gameManualFor(gameId)?.summary ?? '규칙 설명이 준비되어 있습니다.';

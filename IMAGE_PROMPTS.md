# 강아지 이미지 생성 프롬프트

이미지 생성 AI (나노 바나나 / Midjourney / DALL·E 등)로 displayDog용 강아지 스프라이트를 만들기 위한 프롬프트 모음입니다.

## 접근 방식

이미지 생성 AI는 **정지 이미지만** 생성합니다(GIF 직접 생성 X). 두 가지 길이 있습니다.

### A. 단일 정지 PNG × 18장 + 코드로 가짜 모션 (추천)
- 견종 × 단계당 PNG 1장 (걷는 자세 1프레임)
- Swift에서 위아래 bob + 살짝 좌우 스케일 흔들기로 살아있는 느낌
- 사용자 작업량 적고 일관성 유지 쉬움

### B. 걷기 프레임 4장 × 18 = 72장 + Pillow로 GIF 합성
- 같은 강아지의 다른 앞다리 자세를 4장씩
- 같은 강아지를 4번 그릴 때 미묘하게 달라져서 깜빡임 위험
- 매수 많고 까다로움

**기본은 A로 진행 권장.**

---

## 마스터 프롬프트

영어가 결과 안정적입니다. 그대로 복사해서 `[BREED_DESCRIPTION]`, `[STAGE_DESCRIPTION]` 두 자리만 아래 표에서 골라 채우세요.

```
Cute kawaii game sprite of a [BREED_DESCRIPTION], full body side-view profile
facing right, in a mid-walking pose with one front paw lifted slightly forward.
[STAGE_DESCRIPTION] proportions. Big round sparkly black eyes with white shine,
small smiling open mouth, tiny pink cheek blush. Soft pastel cel-shading with
clean subtle outlines and warm highlights. Tamagotchi / Animal Crossing /
Pokemon companion aesthetic — friendly, plump, huggable.

Composition: full body visible, feet resting flat on the bottom edge of the
frame, character centered horizontally.

Background: pure transparent (alpha channel, no white, no color, no shadow).

Output: 1024x1024 square PNG with transparency. No text, no signature,
no border, no shadow on the ground.
```

---

## 견종 변형 — `[BREED_DESCRIPTION]`

| 견종 | 영어 설명 (그대로 복붙) |
|---|---|
| 시바 | `Shiba Inu with warm orange-tan fur, white face mask, white belly, pointed triangular ears with pink inner ear, tightly curled tail over the back` |
| 골든 | `Golden Retriever with soft cream-gold fur, long floppy ears with feathered fringe, long feathered tail` |
| 포메 | `Pomeranian, an extremely fluffy round puff of orange fur, tiny pointed ears barely visible in the fluff, fluffy curled pompom tail` |
| 비글 | `Beagle with white body, large brown saddle patch on the back, long droopy brown floppy ears, white-tipped upright tail` |
| 코기 | `Welsh Corgi with orange-and-white coat (white chest and legs), oversized upright pointed ears, short stubby legs, no visible tail` |
| 푸들 | `Toy Poodle with dark charcoal-grey curly fluffy fur in distinct puffs, floppy curly ears, pompom tail tip` |

## 단계 변형 — `[STAGE_DESCRIPTION]`

| 단계 | 영어 설명 (그대로 복붙) |
|---|---|
| 베이비 (baby) | `tiny chibi puppy, oversized round head, very small body, wobbly short legs, extra-large innocent shiny eyes, exaggerated pink cheek blush` |
| 청소년 (young) | `young adolescent, medium head-to-body ratio, slimmer than the baby, alert posture, curious expression` |
| 성견 (adult) | `fully grown adult, balanced realistic proportions, confident upright pose, calm friendly expression` |

---

## 18장 생성 순서

나노 바나나는 직전 이미지를 참조해서 일관성 잘 유지합니다.

1. **시바 베이비** — 위 마스터 프롬프트 전체를 채워서 첫 생성. 스타일 마음에 들 때까지 재생성.
2. 그 다음부터는 짧게:
   ```
   이전 이미지와 동일한 미술 스타일·해상도·구도·투명 배경을 유지.
   다음을 생성: [새 견종 설명], [새 단계 설명]. 한 마리만 그리고 다른 요소는 추가하지 말 것.
   ```
3. 추천 순서: 한 견종의 3단계를 연속 → 다음 견종으로 (단계 간 일관성 유지에 유리)
   - 시바 베이비 → 시바 청소년 → 시바 성견
   - 골든 베이비 → 골든 청소년 → 골든 성견
   - 포메 → 비글 → 코기 → 푸들 동일

---

## 파일 저장 규칙

받은 PNG를 다음 위치/이름으로 저장:

```
Sources/displayDog/Resources/dogs/
├── shiba/
│   ├── walk_baby.png
│   ├── walk_young.png
│   └── walk_adult.png
├── golden/
│   ├── walk_baby.png
│   ├── walk_young.png
│   └── walk_adult.png
├── pomeranian/
│   ├── walk_baby.png
│   ├── walk_young.png
│   └── walk_adult.png
├── beagle/
│   ├── walk_baby.png
│   ├── walk_young.png
│   └── walk_adult.png
├── corgi/
│   ├── walk_baby.png
│   ├── walk_young.png
│   └── walk_adult.png
└── poodle/
    ├── walk_baby.png
    ├── walk_young.png
    └── walk_adult.png
```

기존에 있는 `.gif` 파일은 지우지 않고 두셔도 됩니다 — 코드가 `.png`를 우선 찾도록 바꿀 예정.

---

## 받은 다음 displayDog 코드에 반영할 작업

PNG 18장 받으면 한 번에:

1. `AnimatedGIF` 로더를 정지 PNG도 지원하도록 확장 (`AnimatedGIF` → `DogSprite`)
2. SwiftUI에서 통통 튀는 **bob 애니메이션** + 살짝 좌우 스케일 모션 추가 → 정지 이미지여도 살아있는 느낌
3. 도감 셀의 실루엣(`brightness(-1)`)도 새 PNG 그대로 사용 — 별도 가공 불필요

---

## 진행 추천

먼저 **시바 베이비 1장만** 생성해서 스타일 확정 → 마음에 들면 나머지 17장 같은 스타일로 진행.

스타일 결정 시 체크 포인트:
- [ ] 배경이 진짜 투명한가 (체크 패턴 또는 알파 보이는지 확인)
- [ ] 발끝이 캔버스 바닥에 닿아 있는가 (걸을 때 baseline 정렬됨)
- [ ] 오른쪽을 보고 있는가 (왼쪽 이동은 코드에서 반전)
- [ ] 다른 요소 없음 (잔디, 그림자, 풍선, 텍스트 등 X)

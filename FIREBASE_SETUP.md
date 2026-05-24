# Firebase 설정 가이드

displayDog의 친구·교류 기능은 **Firebase Authentication (Anonymous)** + **Cloud Firestore** 위에 동작합니다. 아래 순서대로 한 번만 진행하면 됩니다.

`GoogleService-Info.plist`를 `Sources/displayDog/Resources/`에 두기 전까지는 자동으로 **Mock 모드**로 동작하므로, 설정이 끝나기 전에도 빌드/실행은 가능합니다.

---

## 1. Firebase 콘솔에서 프로젝트 만들기

1. <https://console.firebase.google.com/> 접속
2. **프로젝트 만들기** → 이름 `displayDog` (또는 원하는 이름)
3. Google Analytics는 끄거나 켜거나 무관 (이 프로젝트에서는 안 씁니다)

## 2. iOS+ 앱 등록

프로젝트 개요 페이지에서 **iOS+ 아이콘** 클릭.

- **Apple bundle ID**: `com.yourname.displayDog` 처럼 임의 값. 한 번 정하면 바꾸기 어려우므로 신중히.
- **앱 닉네임 / App Store ID**: 비워도 됨
- 다음 → **GoogleService-Info.plist 다운로드** 클릭
- 받은 파일을 다음 경로에 넣습니다:

  ```
  Sources/displayDog/Resources/GoogleService-Info.plist
  ```

- 콘솔에서 "다음" 누를 때 SDK 추가 / 초기화 코드는 모두 **이미 적용되어 있으므로 그냥 다음/완료** 누르세요.

## 3. Authentication 활성화

좌측 메뉴 **빌드 → Authentication → 시작하기**

- **로그인 방법** 탭에서 **Anonymous (익명)** 활성화 → 저장

## 4. Firestore Database 만들기

좌측 메뉴 **빌드 → Firestore Database → 데이터베이스 만들기**

- 위치: `asia-northeast3` (서울) 권장
- 모드: **테스트 모드**로 시작 (30일간 무조건 허용). 실제 서비스로 가기 전엔 5단계 보안 규칙으로 교체.

## 5. 보안 규칙 (테스트 마치고)

콘솔 **Firestore Database → 규칙** 탭에 아래 규칙으로 교체:

```
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {

    // 친구 코드 → uid 역방향 인덱스. 누구나 읽기 가능, 본인만 자기 매핑 작성.
    match /friendCodes/{code} {
      allow read: if request.auth != null;
      allow create: if request.auth != null
                    && request.resource.data.uid == request.auth.uid;
    }

    // 사용자 프로필. 본인만 쓸 수 있고, 인증된 사용자라면 읽기 가능
    // (친구 displayName을 보여주려면 읽기가 필요).
    match /users/{uid} {
      allow read: if request.auth != null;
      allow write: if request.auth != null && request.auth.uid == uid;

      // 자기 친구 목록은 자기만 읽고 쓸 수 있음.
      match /friends/{friendUid} {
        allow read, write: if request.auth != null && request.auth.uid == uid;
      }
    }

    // 방문 문서.
    //  - 보낸 사람 또는 받은 사람만 읽을 수 있음
    //  - 보내는 사람만 create
    //  - 보낸 사람은 recall, 받은 사람은 accept/decline/sendBack
    match /visits/{visitId} {
      allow read: if request.auth != null
                  && (resource.data.fromUid == request.auth.uid
                      || resource.data.toUid == request.auth.uid);

      allow create: if request.auth != null
                    && request.resource.data.fromUid == request.auth.uid
                    && request.resource.data.status == 'pending';

      allow update: if request.auth != null
                    && (resource.data.fromUid == request.auth.uid
                        || resource.data.toUid == request.auth.uid)
                    // status만 바뀌도록 살짝 강제 — 필요 시 더 엄격하게
                    && request.resource.data.fromUid == resource.data.fromUid
                    && request.resource.data.toUid == resource.data.toUid
                    && request.resource.data.dog == resource.data.dog;
    }
  }
}
```

## 6. 필수 인덱스 (자동 생성됨)

앱이 처음 visits 쿼리를 실행하면 Firestore가 **인덱스 자동 생성 링크**를 콘솔 로그에 출력합니다. 그 링크를 클릭만 하면 됩니다.

수동 생성하려면:

- 컬렉션 `visits`, 필드 `toUid` (asc) + `status` (asc)
- 컬렉션 `visits`, 필드 `fromUid` (asc) + `status` (asc)

## 7. 다시 빌드

```bash
swift package resolve
swift build         # 첫 빌드는 5~15분 (firebase-ios-sdk 의존성)
swift run displayDog
```

콘솔에 다음과 같이 찍히면 정상:

```
[Social] Firebase configured (project: displayDog-xxxx, uid: ...)
```

`GoogleService-Info.plist`를 못 찾았으면 다음과 같이 찍힙니다:

```
[Social] No GoogleService-Info.plist found, falling back to Mock mode.
```

이 경우 친구 패널 하단의 주황색 "🐞 가짜 incoming 받기" 버튼이 계속 보입니다.

## 8. 양쪽 테스트

같은 컴퓨터에서 두 번째 사용자를 시뮬레이션하기는 까다롭습니다(같은 Bundle, 같은 UserDefaults). 추천:

- **다른 Mac 계정** 또는 **다른 Mac**에서 같은 코드를 실행
- 또는 임시로 `MyIdentity`의 `friendCode`를 강제로 다른 값으로 바꿔서 양방향 추가

서로의 코드를 친구 패널에 입력 → 한쪽이 "🐾 보내기" → 다른 쪽 친구 패널에 "환영/거절" pending 카드가 실시간으로 떠야 정상.

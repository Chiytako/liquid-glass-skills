# Claude Skills — Liquid Glass UI

Claude の [Skills](https://support.claude.ai/hc/en-us/articles/27960185327764) として使えるスキルセットです。Apple の iOS 26 / macOS Tahoe で導入された **Liquid Glass** デザイン言語を Web と Flutter で実装するための知識・レシピ・ドロップインコードをまとめています。

## スキル一覧

### `liquid-glass-ui` — Web (HTML/CSS + React/Tailwind)

Apple Liquid Glass マテリアルを Web で実装するスキル。フラットな glassmorphism との違いから始まり、全ブラウザで動く Tier A ベースと Chromium 限定の本物屈折 (Tier B)、ポインタ追従スペキュラ (Tier C) を段階的に組み上げる。

| ファイル | 内容 |
|---|---|
| `SKILL.md` | 核となる判断基準・最小動作例・アクセシビリティ・アンチパターン |
| `references/css-svg-recipes.md` | Tier B/C 実装: `feDisplacementMap` 屈折・エッジレンズ生成・ポインタ追従スペキュラ・色収差・`@supports` フォールバック・流動モーフ |
| `references/react-tailwind.md` | `<LiquidGlass>` コンポーネント・`useSpecular` フック・バリアント集 |
| `assets/liquid-glass.css` | ドロップイン用スタイルシート (`.lg` / `.lg--refract` / `.lg--button`) |

### `liquid-glass-flutter` — Flutter / Dart

Apple Liquid Glass マテリアルを Flutter で実装するスキル。`BackdropFilter` + `ImageFilter.compose` による全プラットフォーム対応の Tier A から、Impeller 限定のフラグメントシェーダー屈折 (Tier B) まで。推奨パッケージと手書きゼロ依存の両方をカバー。

| ファイル | 内容 |
|---|---|
| `SKILL.md` | 核となる判断基準・Tier A 最小例・`ImageFilter.compose` と彩度行列・アクセシビリティ・GPU 予算・Cupertino 移行 |
| `references/packages.md` | `liquid_glass_renderer` / `liquid_glass_widgets` の使い分けと API |
| `references/hand-rolled.md` | スクワークル+Fresnel リム Tier A・タッチ追従スペキュラ・スプリングモーフ・Tier B シェーダー配線 |
| `assets/liquid_glass.dart` | ドロップイン用 Flutter ウィジェット (Tier A、全バージョン対応) |

## インストール

`.skill` ファイルは [Releases](../../releases) からダウンロードできます。Claude の設定画面でスキルとしてインストールしてください。

## ライセンス

MIT

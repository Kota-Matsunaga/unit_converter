# unit_converter

![test](https://github.com/Kota-Matsunaga/unit_converter/actions/workflows/test.yml/badge.svg)

`std_msgs/msg/Float64` の値を受け取り、角度（deg / rad）や速度（km/h / m/s）に単位変換して別のトピックへ配信する ROS 2 パッケージです。`NaN` や `inf`、`-inf` といった異常値や未対応のモードが指定された場合は配信せずにログへ警告・エラーを出します。

## 誰の役に立つか・利用シーン
- ロボットやセンサの値を扱いたい人：度（deg）で届く角度をラジアン（rad）に直したり、km/h と m/s を切り替えたりする処理を、毎回計算式を書かずにノードとして挟みたいとき。
- 実験や動作確認をしたい人：ノードを起動したまま `mode` パラメータを切り替えながら、同じトピック構成で複数の単位変換を試したいとき。

## 必要なソフトウェア・テスト環境
- ROS 2 Jazzy
- Python 3
- 動作確認環境：Ubuntu 24.04 (WSL2) / GitHub Actions (`ros:jazzy`)

## インストール・ビルド方法
```bash
$ cd ~/ros2_ws/src
$ git clone https://github.com/Kota-Matsunaga/unit_converter.git
$ cd ~/ros2_ws
$ colcon build --packages-select unit_converter
$ source install/setup.bash
```

## 使い方・実行結果
`/input_value`（`std_msgs/msg/Float64`）を購読し、変換後の値を `/output_value`（`std_msgs/msg/Float64`）へ配信します。

ノードを起動します（デフォルトは `deg_to_rad`）。

```bash
$ ros2 run unit_converter unit_converter
```

別のターミナルを2つ開き、それぞれ `source ~/ros2_ws/install/setup.bash` を実行します。片方で出力を監視します。

```bash
$ ros2 topic echo /output_value
```

もう片方から値を送信します。

```bash
$ ros2 topic pub --once /input_value std_msgs/msg/Float64 "{data: 180.0}"
```

監視側のターミナルに次の結果が表示されます。

```text
data: 3.141592653589793
---
```

`NaN`・`inf`・`-inf` を送った場合は `/output_value` には配信されず、ノード側に警告ログ（`Ignored non-finite value: ...`）が出ます。

```bash
$ ros2 topic pub --once /input_value std_msgs/msg/Float64 "{data: .nan}"
```

実行中に `mode` を切り替えると、次の受信メッセージから反映されます。

```bash
$ ros2 param set /unit_converter mode ms_to_kmh
$ ros2 topic pub --once /input_value std_msgs/msg/Float64 "{data: 10.0}"
```

監視側のターミナルに `data: 36.0` が表示されます。起動時にモードを指定したい場合は次のようにします。

```bash
$ ros2 run unit_converter unit_converter --ros-args -p mode:=kmh_to_ms
```

## ノード
- `unit_converter`：`mode` パラメータで指定された単位変換を行うノード
  - 購読するトピック：`/input_value`（`std_msgs/msg/Float64`）
  - 配信するトピック：`/output_value`（`std_msgs/msg/Float64`）

## パラメータ
- `mode`（string、デフォルト：`deg_to_rad`）
  - `deg_to_rad`：度（deg）からラジアン（rad）へ変換する
  - `rad_to_deg`：ラジアン（rad）から度（deg）へ変換する
  - `kmh_to_ms`：km/h から m/s へ変換する
  - `ms_to_kmh`：m/s から km/h へ変換する

未対応の値を指定した場合は `/output_value` には配信されず、エラーログ（`Unknown mode: ...`）が出ます。

## テスト
ビルド済みの状態で以下を実行すると、4種類の変換・負の値・異常値（`.nan` / `.inf` / `-.inf`）・未対応モードをまとめて確認します。

```bash
$ bash ~/ros2_ws/src/unit_converter/test/test.bash
OK
$ echo $?
0
```

## 著作権・ライセンス
- このソフトウェアパッケージは、3条項BSDライセンスの下、再頒布および使用が許可されます。詳細は `LICENSE` を参照してください。
- © 2026 Kota Matsunaga

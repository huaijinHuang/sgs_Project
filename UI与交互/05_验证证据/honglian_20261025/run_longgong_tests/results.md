# 龙公规则验证

- 依据：2/2 · 蛊杀 · 亚仙尊篇、宿命大战篇
- 执行命令：`run_longgong_tests.gd`
- 结果：全部通过
- 套件数：1
- 用例数：37（通过 37，失败 0）
- 断言数：2017（失败 0）
- 运行期错误：0（引擎 SCRIPT ERROR；任一存在即视为失败）

| 套件 | 用例 | 断言 | 结果 |
|---|---|---|---|
| longgong | separate chapters, lord hand limit, directed qi wall and slash targets | 17 | 通过 |
| longgong | HP loss per point versus damage per event and outgoing boost | 11 | 通过 |
| longgong | longjia judgment 0 | 6 | 通过 |
| longgong | longjia judgment 1 | 6 | 通过 |
| longgong | longya bypasses armor and does not bypass skill longjia | 6 | 通过 |
| longgong | sanqi suit branch [0, 0, 0] | 9 | 通过 |
| longgong | sanqi suit branch [0, 1, 0] | 9 | 通过 |
| longgong | sanqi suit branch [0, 1, 2] | 17 | 通过 |
| longgong | sanqi selects all remaining others when fewer than three | 7 | 通过 |
| longgong | all 64 suit sequences agree across public faces, confirmation and effects | 760 | 通过 |
| longgong | treasure final suit agrees with sanqi heart | 12 | 通过 |
| longgong | treasure final suit agrees with sanqi club | 13 | 通过 |
| longgong | vanilla full match rounds 5 dead=false | 34 | 通过 |
| longgong | vanilla full match rounds 5 dead=true | 28 | 通过 |
| longgong | vanilla full match rounds 8 dead=false | 52 | 通过 |
| longgong | vanilla full match rounds 8 dead=true | 46 | 通过 |
| longgong | sanqi rescue after own peach refusal false | 14 | 通过 |
| longgong | sanqi rescue after own peach refusal true | 15 | 通过 |
| longgong | sangong delegate dodge false | 13 | 通过 |
| longgong | sangong delegate dodge true | 15 | 通过 |
| longgong | sangong responds to nanmanruqin | 19 | 通过 |
| longgong | sangong responds to wuzhongshengyou | 22 | 通过 |
| longgong | sangong responds to jiedaosharen | 21 | 通过 |
| longgong | sangong supplied peach precedes optional sanqi rescue | 6 | 通过 |
| longgong | empty decks yield no-result longjia; independent shang marks still grow | 7 | 通过 |
| longgong | round-disabled sanqi cannot rescue after peach refusal | 9 | 通过 |
| longgong | longren jimie is direct dying, no damage/loss, peach/wine immune | 21 | 通过 |
| longgong | 13 shang cause immediate death, no rescue window | 9 | 通过 |
| longgong | independent shang survives save and damage after restore | 5 | 通过 |
| longgong | known physical-shang save upgrades to marks and releases its cards | 12 | 通过 |
| longgong | bulk mark gain stops at13 and kills once | 3 | 通过 |
| longgong | benghuai only own turn owner=1 flipped=false | 5 | 通过 |
| longgong | benghuai only own turn owner=1 flipped=true | 5 | 通过 |
| longgong | benghuai only own turn owner=3 flipped=false | 5 | 通过 |
| longgong | benghuai only own turn owner=3 flipped=true | 5 | 通过 |
| longgong | complete seeded match with original heroes | 770 | 通过 |
| longgong | benghuai does not trigger when another turn ends through death | 3 | 通过 |

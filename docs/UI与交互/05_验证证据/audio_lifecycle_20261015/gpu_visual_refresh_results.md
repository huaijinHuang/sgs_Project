# 全流程视觉、音效与终局结算验证

- 依据：Synthetic viewport input; real death settlement fixtures; GPU captures when requested
- 执行命令：`run_visual_refresh_tests.gd`
- 结果：全部通过
- 套件数：1
- 用例数：9（通过 9，失败 0）
- 断言数：673（失败 0）
- 运行期错误：0（引擎 SCRIPT ERROR；任一存在即视为失败）

| 套件 | 用例 | 断言 | 结果 |
|---|---|---|---|
| visual_refresh_audio_and_terminal | lobby selection library settings and audio controls | 42 | 通过 |
| visual_refresh_audio_and_terminal | 5 seats camp_lord real terminal result | 54 | 通过 |
| visual_refresh_audio_and_terminal | 5 seats camp_rebel real terminal result | 54 | 通过 |
| visual_refresh_audio_and_terminal | 5 seats camp_spy real terminal result | 54 | 通过 |
| visual_refresh_audio_and_terminal | 8 seats camp_lord real terminal result | 60 | 通过 |
| visual_refresh_audio_and_terminal | 8 seats camp_rebel real terminal result | 60 | 通过 |
| visual_refresh_audio_and_terminal | 8 seats camp_spy real terminal result | 60 | 通过 |
| visual_refresh_audio_and_terminal | repeated matches retain a fixed audio bank and release stopped playback | 288 | 通过 |
| visual_refresh_audio_and_terminal | audio buffers released before engine shutdown | 1 | 通过 |

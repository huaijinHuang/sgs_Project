# 六套音效风格与点击反馈回归

- 依据：separate input voices, original WAV bank, levels and preview cancellation
- 执行命令：`run_audio_style_tests.gd`
- 结果：全部通过
- 套件数：1
- 用例数：9（通过 9，失败 0）
- 断言数：432（失败 0）
- 运行期错误：0（引擎 SCRIPT ERROR；任一存在即视为失败）

| 套件 | 用例 | 断言 | 结果 |
|---|---|---|---|
| selectable_sound_banks_and_responsive_clicks | hover, windows and judgment stay silent | 1 | 通过 |
| selectable_sound_banks_and_responsive_clicks | rapid direct clicks bypass battle clocks without stealing battle voice | 3 | 通过 |
| selectable_sound_banks_and_responsive_clicks | rapid mixed events cannot bypass shared battle cooldown | 2 | 通过 |
| selectable_sound_banks_and_responsive_clicks | same-cue burst remains bounded at every playback speed | 3 | 通过 |
| selectable_sound_banks_and_responsive_clicks | victory replaces effects and protects quiet ending | 2 | 通过 |
| selectable_sound_banks_and_responsive_clicks | mute, zero volume and reset | 5 | 通过 |
| selectable_sound_banks_and_responsive_clicks | soft attack and bounded waveform | 404 | 通过 |
| selectable_sound_banks_and_responsive_clicks | preview cancellation and exported samples | 11 | 通过 |
| selectable_sound_banks_and_responsive_clicks | cached banks released before audio server shutdown | 1 | 通过 |

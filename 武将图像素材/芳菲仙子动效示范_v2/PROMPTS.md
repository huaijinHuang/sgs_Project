# 本轮关键姿态补画

使用内置 `image_gen.imagegen`，不是 CLI。两张图均以原目录中对应原画为编辑目标，使用不透明完整画布；生成后保存为本目录 `assets/` 下的新文件。原画没有覆盖。实际预览只使用活动部位的局部信息。

## 现实版 → assets/real-write-key.png

> Precise local animation key pose edit, exact same 1024x1536 full canvas. This provided image is the edit target and immutable character identity and scene reference. Preserve the woman's face, head, hair, torso, dress, legs, feet, stationary other hand, furniture, camera and lighting EXACTLY in original positions. Change ONLY her writing forearm, writing hand holding the red pen and the associated knit cuff: she has written a short annotation to the RIGHT, so shift the pen tip and her gripping hand approximately 28 pixels right on the paper, keeping pen tip touching paper at about (339,562) rather than (311,559). Let the forearm naturally follow by sliding and rotating a little at the elbow, with a softly bent wrist and natural knit cuff folds. The hand remains normal and anatomically correct, keeps all fingers, the same red pen and same pen length. Upper arm and shoulder stay stable. The changed pose should be a clear readable MID-STROKE keyframe for calm handwriting, not a frozen rotation of a cardboard cutout. Reconstruct only newly exposed paper and clothing around this local arm motion. Output ONE full-frame aligned image, no labels, no montage, no added magic. The intended edit is a normal fully clothed person writing at a desk.

实际生成的位移比提示词中的 28 像素大；预览使用部分姿态进度，将书写行程控制在约 40 像素。没有把要求值写成已达到的生成精度。

## 神化版 → assets/divine-write-key.png

> Precise local animation key pose edit, exact same 1024x1536 full canvas. The provided image is the edit target and immutable character identity and scene reference. Preserve the woman's face, head, hair, torso, lavender dress, legs, feet, stationary other hand, furniture, camera and lighting EXACTLY in their original positions. Change ONLY her writing forearm, writing hand holding the red brush and its loose sleeve: she has lifted the brush from the manuscript and made a small graceful outward brush flourish. The brush tip is clearly lifted about 65 pixels above the paper and 25 pixels right of its original location, to approximately (323,479) from (298,544). The wrist leads the short elegant arc, forearm follows naturally with a gentle elbow bend, and the loose sleeve drapes with a slight trailing fold. The gripping fingers securely hold the SAME red brush with SAME shaft length, anatomically natural hand. Upper arm and shoulder remain almost in place. This is a READABLE mid-flourish animation key pose of a fully clothed seated calligrapher, not a rigid cardboard arm rotation. Reconstruct only the local paper and clothing revealed by this arm movement. Output ONE full-frame aligned image, no labels, no montage, no added magic or light streak.

实际生成提笔幅度比提示值更大，笔杆投影长度也有变化；局部渲染对笔杆长度做归一，使用部分姿态进度并加横向挥笔曲线。袖口与手指纹理仍待进一步定稿。

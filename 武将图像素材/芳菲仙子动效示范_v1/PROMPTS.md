# 补图提示词与结果

使用 Codex 内置 `image_gen.imagegen`；没有使用 CLI/API Key。所有生成图均为新文件，没有覆盖输入原画。人物面容、尺寸、服饰、背景和构图必须保持原图，生成候选未达到这个条件时不进入正式动作。

## 已采用的遮挡底图

现实版腿部底图，以现实版原图为编辑目标：

> Use case: precise-object-edit. Production animation clean plate, one image only, exact original 1024 x 1536 canvas and composition. Input image is edit target and immutable identity/composition reference. Preserve face, head, hair, torso, clothes, crossed upper knee, left-on-screen writing arm, all furniture, paper, lighting, other leg and heeled shoe exactly. Remove ONLY the exposed foreground crossed lower leg from just below the knee through ankle and bare foot, and reconstruct the chair/floor/cloth background that would naturally be occluded behind that limb. Keep the upper knee and body and skirt untouched. The removed area runs approximately from (530,755) through (490,1060) to bare toes around (340,1240), at the original 1024x1536 resolution. This is a clean background for later compositing the original rigid lower-leg cutout with a tiny knee rotation. No new limbs, no text, no labels, no montage. Preserve original framing and do not reimagine the portrait.

结果：`assets/real-leg-cleanplate.png`。仅使用被活动腿轮廓覆盖的局部。

现实版空场景，以现实版原图为编辑目标：

> Use case precise-object-edit. Asset: empty interior background plate for an animation. Remove the entire seated person and all clothing and shoes belonging to the person. Show the empty wooden chair, writing desk, manuscript, lamp-lit room and floor. Reconstruct the chair back and seat, desk edge and floor naturally. Preserve all existing scene objects and original composition: 1024x1536 full canvas, fixed camera, warm brass desk lamp, books, porcelain cup, moonlit window, flowers, wooden chair and rug. Keep every background detail outside the removed subject as close to the original as possible. The result must be an EMPTY ROOM SCENE, no people or body parts, no mannequin, no text labels, no montage. The input is the exact scene layout reference. One image.

随后以空场景结果为编辑目标去掉生成的纸上红笔：

> Precise object edit of supplied EMPTY ROOM image. Remove ONLY the red pen lying diagonally on the manuscript at x270..430 y530..560; fill with matching manuscript paper. Nothing else changes. Keep 1024x1536 exact canvas and all furniture, room, books, lamp, paper and cup as-is. Output same empty room without that pen, one image, no people, no text labels.

结果：`assets/real-empty.png`。仅局部使用，不以生成场景替换固定原画。

神化版空场景，以神化版原图为编辑目标：

> Precise object edit. Asset: EMPTY fantasy pavilion scene background cleanplate for an animation. Input is exact scene composition reference. Remove the entire seated person and all clothing and shoes belonging to the person. Show the empty jade couch and its cushions, desk, manuscript scroll, steps and floor. Reconstruct hidden furniture and background naturally. Preserve all existing scene layout and scene objects outside the removed subject: ornate lit lantern on left, flower tree, books, jade desk and white porcelain cup, scroll, lakeside at night, fixed camera, same color and lighting. One 1024x1536 image, original framing. Empty pavilion scene only, no people or body parts, no mannequins, no writing tools on the manuscript or scroll, no text labels or montage. Do not add new petals or extra magic.

结果：`assets/divine-empty.png`。

## 未验收的脚趾关键姿态候选

分别引用两版各自原图，使用同一模板；神化版 seated writing portrait 改为 seated fantasy calligraphy portrait：

> Use case identity-preserve, precise local animation key pose. Keep this complete supplied adult woman's seated writing portrait EXACTLY as-is: same original 1024x1536 canvas, same facial identity, pose, clothing and background, camera fixed. Change only a very subtle natural relaxation of the already-visible toes of the foreground bare foot, once: toes extend and separate by just 1-2 pixels at full resolution, normal joint articulation with identical toe lengths and identical foot silhouette overall, no exaggerated flexion. An ordinary neutral seated relaxation pose, no glamour or emphasis. Do not move the ankle or leg. Preserve everything else pixel-aligned. Output a single full-frame key pose, no collage, no text.

结果：`assets/real-toes-candidate.png`、`assets/divine-toes-candidate.png`。实际轮廓与肤色仍有漂移，默认禁用，未宣称达到 1–2 像素目标。

## 未采用的透明人物主体候选

分别以两版原图为编辑目标，`transparent_background=true`。现实版最终提示词：

> Use case background-extraction. Extract the fully clothed seated adult woman from this exact portrait as a transparent-background animation base layer. Keep her entire existing outfit (ivory knit cardigan and long lavender dress), face, hair, both arms, pen, crossed legs, foot and worn shoe exactly as depicted. Preserve the full 1024x1536 canvas and original position, scale, color and proportions. Remove only all scenery and furniture, lamp, table, paper, books, chair, cup, floor, flowers and the spare unworn shoe. Do not recenter, crop, pose or redraw the subject. Absolutely no other changes to the person. One single aligned transparent PNG layer, no labels, no montage. Intended as a neutral technical game character cutout, original modest clothing retained.

神化版最终提示词：

> Use case background-extraction. Extract the fully clothed seated adult woman from this exact portrait as a transparent-background animation base layer. Keep her entire existing lavender fantasy dress, sleeves and drapery, face, hair, both arms, brush, crossed legs, foot and worn crystal shoe exactly as depicted. Preserve the full 1024x1536 canvas and original position, scale, color and proportions. Remove only all scenery and furniture, lantern, table, scroll, books, couch, cup, floor, flowers and the spare unworn shoe. Do not recenter, crop, pose or redraw the subject. Absolutely no other changes to the person. One single aligned transparent PNG layer, no labels, no montage. Intended as a neutral technical game character cutout, original modest clothing retained.

结果：`candidates/real-body.png`、`candidates/divine-body.png`。含真实 alpha，但有光晕与局部位置改变，未接入预览。

## 失败记录

现实版局部移除写字手臂的补图请求被图像工具内容审核拒绝，没有可用输出。未把失败算作已完成素材；后续改用完整空场景背景制作，而原人物动作继续用原画像素裁层。

## 程序化渲染

花瓣、莲纹、光痕和鞋缘折光由 `motion.js` 绘制；透明裁层由本地浏览器渲染导出。它们是代码生成的特效 / 原画裁层，不是上述 imagegen 提示词生成的精确人物分层。

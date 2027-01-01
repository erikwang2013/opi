// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

// 动态插画皮肤（2026-10-31 用户裁决：动态背景就是皮肤，全端同一套）。
//
// 绘制在 `shared/scene`（Kotlin Compose），由 SceneArtGeneratorTest 渲成
// `shared/scene/art/scene-<id>.png`；构建前拷进 `resources/base/media/scene_<id>.png`。
// 本端只显示图片 + 用主题默认纯色皮肤取色。id 与其它端持久化字面值一致。

export const OPI_ATLAS: number[] = [205, 209, 209, 213, 214, 159, 138, 138, 192, 215, 204, 206, 139, 221, 220, 223];

export class SceneSkin {
  id: string;
  label: string;
  /** `SKINS` 下标（主题自带的默认纯色皮肤）。 */
  skin: number;
  image: Resource;

  constructor(id: string, label: string, skin: number, image: Resource) {
    this.id = id;
    this.label = label;
    this.skin = skin;
    this.image = image;
  }
}

export const SCENES: SceneSkin[] = [
  new SceneSkin('meadow', 'Meadow', 3, $r('app.media.scene_meadow')),
  new SceneSkin('forest', 'Forest', 11, $r('app.media.scene_forest')),
  new SceneSkin('garden', 'Garden', 5, $r('app.media.scene_garden')),
  new SceneSkin('night', 'Starry night', 9, $r('app.media.scene_night')),
  new SceneSkin('city', 'City', 6, $r('app.media.scene_city')),
  new SceneSkin('mountain', 'Mountains', 6, $r('app.media.scene_mountain')),
  new SceneSkin('sea', 'Sea', 6, $r('app.media.scene_sea')),
  new SceneSkin('pond', 'Pond', 5, $r('app.media.scene_pond')),
  new SceneSkin('autumn', 'Autumn', 8, $r('app.media.scene_autumn')),
  new SceneSkin('winter', 'Snow', 1, $r('app.media.scene_winter')),
  new SceneSkin('mist', 'Mist', 3, $r('app.media.scene_mist')),
  new SceneSkin('vegetable', 'Vegetable', 5, $r('app.media.scene_vegetable')),
  new SceneSkin('sunset', 'Setting sun', 8, $r('app.media.scene_sunset')),
  new SceneSkin('study', 'Study', 3, $r('app.media.scene_study')),
  new SceneSkin('kitchen', 'Kitchen', 3, $r('app.media.scene_kitchen')),
  new SceneSkin('countryside', 'Countryside', 5, $r('app.media.scene_countryside')),
  new SceneSkin('streetlight', 'Streetlight', 9, $r('app.media.scene_streetlight')),
  new SceneSkin('dogs', 'Dogs', 7, $r('app.media.scene_dogs')),
  new SceneSkin('cats', 'Cats', 10, $r('app.media.scene_cats')),
];

export function sceneById(id: string): SceneSkin | undefined {
  return SCENES.find((s: SceneSkin) => s.id === id);
}

export function sceneLabel(id: string): string {
  const s: SceneSkin | undefined = sceneById(id);
  return s === undefined ? '' : s.label;
}

/** 背景图；未知 id 回 fallback（调用方只在 id 非空时调）。 */
export function sceneImage(id: string): Resource {
  const s: SceneSkin | undefined = sceneById(id);
  return s === undefined ? $r('app.media.scene_meadow') : s.image;
}

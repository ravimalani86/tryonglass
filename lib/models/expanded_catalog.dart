// Local procedural catalog. No runtime downloads or external assets required.
part of 'glasses.dart';

class _Family {
  final String id, name, recommendation;
  final FrameCategory category;
  final double opening, depth;
  const _Family(this.id, this.name, this.category, this.recommendation,
      this.opening, this.depth);
}

const _families = <_Family>[
  _Family('classic_black', 'Wayfarer', FrameCategory.sunglasses,
      'classic_black', .85, .035),
  _Family('optical_black', 'Optical', FrameCategory.eyeglasses, 'optical_black',
      .925, .023),
  _Family('blue_aviator', 'Aviator', FrameCategory.aviators, 'blue_aviator',
      .96, .015),
  _Family('round_sun', 'Round Sun', FrameCategory.sunglasses, 'round_sun', .91,
      .026),
  _Family('soft_round', 'Soft Round', FrameCategory.eyeglasses, 'soft_round',
      .94, .02),
  _Family('cat_eye', 'Cat Eye', FrameCategory.eyeglasses, 'classic_black', .885,
      .027),
  _Family('rectangle', 'Rectangle', FrameCategory.eyeglasses, 'optical_black',
      .925, .024),
  _Family('hexagon', 'Hexagon', FrameCategory.eyeglasses, 'optical_black', .96,
      .015),
  _Family('browline', 'Browline', FrameCategory.eyeglasses, 'classic_black',
      .895, .026),
  _Family('oval', 'Oval', FrameCategory.eyeglasses, 'soft_round', .95, .019),
  _Family('square_sun', 'Square Sun', FrameCategory.sunglasses, 'classic_black',
      .875, .034),
  _Family('navigator', 'Navigator', FrameCategory.aviators, 'blue_aviator', .95,
      .019),
];

const _palettes = <(String, int, int, LensTint)>[
  ('Onyx', 0xff181b22, 0xff5a616e, LensTint.smoke),
  ('Gold', 0xffad8545, 0xffead4a3, LensTint.amber),
  ('Ocean', 0xff275c90, 0xff88bfe7, LensTint.ocean),
  ('Rose', 0xffa65c76, 0xffe8b4c6, LensTint.rose),
  ('Forest', 0xff2f6650, 0xff89b69e, LensTint.green),
  ('Silver', 0xff8b929d, 0xffedf0f3, LensTint.ice),
  ('Plum', 0xff623c82, 0xffb59bd1, LensTint.violet),
  ('Copper', 0xff9b5d3c, 0xffe6b58b, LensTint.sunset),
];

/// 12 silhouette families × 8 distinct material combinations = 96 designs,
/// available immediately alongside the original and weekly catalog.
final libraryFrames = List<GlassesFrame>.unmodifiable([
  for (final family in _families)
    for (final (index, palette) in _palettes.indexed)
      GlassesFrame('library_${family.id}_$index',
          '${family.name} ${palette.$1}', family.category,
          variant: FrameVariant(
              family.id,
              0,
              palette.$2,
              palette.$3,
              family.category == FrameCategory.eyeglasses
                  ? LensTint.clear.top
                  : palette.$4.top,
              family.category == FrameCategory.eyeglasses
                  ? LensTint.clear.bottom
                  : palette.$4.bottom,
              (family.opening + (index % 3 - 1) * .008).clamp(.82, .98),
              family.depth + (index % 2) * .002,
              recommendationBase: family.recommendation))
]);

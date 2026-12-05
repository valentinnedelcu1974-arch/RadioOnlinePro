class PhotoLook {
  final String name;
  final List<double> matrix;
  const PhotoLook(this.name, this.matrix);
}
const identityMatrix = <double>[1,0,0,0,0, 0,1,0,0,0, 0,0,1,0,0, 0,0,0,1,0];
const looks = <PhotoLook>[
  PhotoLook('Original', identityMatrix),
  PhotoLook('Neon', [.9,0,.4,0,10, 0,1.3,.3,0,0, .4,0,1.6,0,20, 0,0,0,1,0]),
  PhotoLook('Cyber', [0,.6,1,0,0, .3,.3,.9,0,0, 1,.2,.5,0,10, 0,0,0,1,0]),
  PhotoLook('VHS', [1.2,.3,0,0,15, .1,.9,.1,0,5, 0,.2,.8,0,-5, 0,0,0,1,0]),
  PhotoLook('Sunset', [1.3,.2,0,0,20, .1,1,0,0,0, 0,0,.7,0,-10, 0,0,0,1,0]),
  PhotoLook('Noir', [.33,.59,.11,0,0, .33,.59,.11,0,0, .33,.59,.11,0,0, 0,0,0,1,0]),
  PhotoLook('Dream', [1.1,.1,.2,0,25, .1,1,.2,0,15, .2,.1,1.2,0,35, 0,0,0,1,0]),
  PhotoLook('Clean', [1.05,0,0,0,4, 0,1.05,0,0,4, 0,0,1.05,0,4, 0,0,0,1,0]),
  PhotoLook('Aurora', [.7,.2,.2,0,8, 0,1.15,.2,0,8, .2,.2,1.35,0,20, 0,0,0,1,0]),
  PhotoLook('Golden', [1.15,.1,0,0,12, .05,1.05,0,0,5, 0,.05,.85,0,0, 0,0,0,1,0]),
  PhotoLook('Ice', [.85,0,.1,0,0, 0,1.05,.1,0,8, .1,.1,1.2,0,15, 0,0,0,1,0]),
  PhotoLook('Rose', [1.1,.05,.1,0,12, 0,.9,.05,0,2, .1,0,1.05,0,8, 0,0,0,1,0]),
  PhotoLook('Emerald', [.85,.1,0,0,0, .1,1.15,.05,0,4, 0,.1,.9,0,0, 0,0,0,1,0]),
  PhotoLook('Silver', [.42,.65,.13,0,-12, .42,.65,.13,0,-12, .42,.65,.13,0,-12, 0,0,0,1,0]),
  PhotoLook('Classic Film', [1.12,.05,0,0,-8, .03,1.08,0,0,-4, 0,.05,.92,0,4, 0,0,0,1,0]),
  PhotoLook('Blue Hour', [.8,0,.1,0,-5, 0,.96,.08,0,0, .05,.1,1.25,0,15, 0,0,0,1,0]),
  PhotoLook('Vintage Chrome', [1.24,0,0,0,-15, 0,1.12,0,0,-8, 0,0,1.18,0,-12, 0,0,0,1,0]),
  PhotoLook('Soft Portrait', [.95,.1,.04,0,14, .04,.96,.04,0,10, .03,.05,.96,0,10, 0,0,0,1,0]),
  PhotoLook('Sepia', [.393,.769,.189,0,0, .349,.686,.168,0,0, .272,.534,.131,0,0, 0,0,0,1,0]),
  PhotoLook('Candy Pop', [1.35,-.1,0,0,5, -.1,1.25,0,0,5, 0,-.1,1.35,0,10, 0,0,0,1,0]),
  PhotoLook('Cinema Teal', [1.12,.10,0,0,-12, 0,1.08,.08,0,-5, 0,.22,.85,0,8, 0,0,0,1,0]),
  PhotoLook('Amber Roll', [1.12,.1,0,0,8, .03,.98,0,0,8, 0,.04,.78,0,4, 0,0,0,1,0]),
  PhotoLook('Faded Mono', [.24,.49,.09,0,24, .24,.49,.09,0,24, .24,.49,.09,0,24, 0,0,0,1,0]),
  PhotoLook('Silver Contrast', [.35,.72,.13,0,-25, .35,.72,.13,0,-25, .35,.72,.13,0,-25, 0,0,0,1,0]),
  PhotoLook('Film Negative', [-1,0,0,0,255, 0,-1,0,0,255, 0,0,-1,0,255, 0,0,0,1,0]),
  PhotoLook('Honey Light', [1.14,.08,0,0,12, .02,1.03,0,0,10, 0,0,.82,0,7, 0,0,0,1,0]),
];
List<double> blendedMatrix(int index, double intensity) {
  final m = looks[index.clamp(0, looks.length - 1)].matrix;
  final amount = intensity.clamp(0.0, 1.0);
  return List.generate(20, (i) => identityMatrix[i] + (m[i] - identityMatrix[i]) * amount);
}
class CreatorPreset {
  final String id;
  final String title;
  final String titleRo;
  final String detail;
  final String detailRo;
  final int look;
  final double ratio;
  const CreatorPreset(this.id, this.title, this.titleRo, this.detail, this.detailRo, this.look, this.ratio);
}
const creatorPresets = [
  CreatorPreset('creator', 'Creator', 'Creator', 'Vertical stories & before/after', 'Povești verticale și înainte/după', 1, 9/16),
  CreatorPreset('shop', 'Small shop', 'Mic magazin', 'Clean, square product photos', 'Fotografii curate, pătrate pentru produse', 7, 1),
  CreatorPreset('profile', 'Profile', 'Profil', 'A consistent portrait style', 'Un stil consecvent pentru portrete', 5, 4/5),
];

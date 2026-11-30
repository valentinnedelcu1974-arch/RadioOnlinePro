import 'package:flutter/material.dart';
class LightPreset {
  final String name;
  final Color color;
  final double strength;
  const LightPreset(this.name,this.color,this.strength);
}
const lightPresets = [
  LightPreset('Original',Colors.white,0),LightPreset('Club',Color(0xFFDA21FF),.3),
  LightPreset('Night',Color(0xFF2D48FF),.22),LightPreset('Street',Color(0xFFFFA23D),.2),
  LightPreset('Sunny',Color(0xFFFFDA80),.15),LightPreset('Moon',Color(0xFFA3CCFF),.2),
  LightPreset('Mercury',Color(0xFFC3C2B8),.2),LightPreset('Venus',Color(0xFFFFCD8B),.25),
  LightPreset('Earth',Color(0xFF31E5BA),.18),LightPreset('Mars',Color(0xFFFF593D),.3),
  LightPreset('Jupiter',Color(0xFFDAAF7D),.22),LightPreset('Saturn',Color(0xFFEED5A5),.23),
  LightPreset('Uranus',Color(0xFF70FFE9),.25),LightPreset('Neptune',Color(0xFF315CFF),.3),
  LightPreset('Cinema',Color(0xFF27D5D8),.2),LightPreset('Movie',Color(0xFFFF8F51),.19),
  LightPreset('Concert',Color(0xFFFF2688),.32),LightPreset('Sunset',Color(0xFFFF694A),.25),
  LightPreset('Disco',Color(0xFF37F6FF),.35),LightPreset('Golden hour',Color(0xFFFFC05F),.2),
  LightPreset('Red',Colors.red,.25),LightPreset('Green',Colors.greenAccent,.25),
  LightPreset('Blue',Colors.blue,.25),LightPreset('Violet',Colors.purpleAccent,.25),
];
const makeupColors = [Color(0xFFDE3261),Color(0xFFB51435),Color(0xFFFF826D),Color(0xFF90345D),Color(0xFF593146),Color(0xFFDA9C8D),Color(0xFFBC7FE0),Color(0xFF2C8CA0),Color(0xFFDEA945),Color(0xFF261A25)];
const foundationColors = [Color(0xFFFFE5CF),Color(0xFFF5D2B8),Color(0xFFE7BA98),Color(0xFFD8A17B),Color(0xFFC58C63),Color(0xFFAB704E),Color(0xFF8C583C),Color(0xFF70412E),Color(0xFF532F23),Color(0xFF382019)];
const backgroundNames = ['Original','Solid','Studio','Sunset','Beach','Mountain','Tropical','Aurora','Moon','Mars','Paris','New York','Tokyo','Gallery'];

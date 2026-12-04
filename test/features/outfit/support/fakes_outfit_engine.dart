import 'package:stylemate/features/wardrobe/models/disponibilidad.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';

/// Prenda controlada para el motor: metadatos explícitos y foto firmada
/// simulada. Nunca se persiste ni se envía a ningún servicio.
Garment prendaMotor(
  String id, {
  required String categoria,
  String? subcategoria,
  String? clima,
  List<String> ocasiones = const <String>[],
  String? estilo,
  String? color,
  String? colorDominante,
  String? fotoUrl,
  bool activa = true,
  String disponibilidad = Disponibilidad.disponible,
}) => Garment(
  id: id,
  photoPath: 'u-1/$id.jpg',
  categoria: categoria,
  subcategoria: subcategoria,
  clima: clima,
  ocasiones: ocasiones,
  estilo: estilo,
  color: color,
  colorDominante: colorDominante,
  photoUrl: fotoUrl ?? 'https://fotos.stylemate.test/$id.jpg',
  createdAt: DateTime(2026),
  activa: activa,
  disponibilidad: disponibilidad,
);

/// Inventario mínimo con las cuatro estructuras posibles y varios tipos de
/// calzado reales del catálogo de M2.
List<Garment> inventarioMotor() => <Garment>[
  prendaMotor('top-1', categoria: 'blusas-tops', estilo: 'casual'),
  prendaMotor('pantalon-1', categoria: 'pantalones', estilo: 'casual'),
  prendaMotor('falda-1', categoria: 'faldas', estilo: 'casual'),
  prendaMotor('short-1', categoria: 'shorts', estilo: 'casual'),
  prendaMotor('vestido-1', categoria: 'vestidos', estilo: 'casual'),
  prendaMotor(
    'z-tenis',
    categoria: 'calzado',
    subcategoria: 'tenis',
    estilo: 'casual',
  ),
  prendaMotor(
    'z-tacones',
    categoria: 'calzado',
    subcategoria: 'Tacones',
    estilo: 'casual',
  ),
  prendaMotor(
    'z-botas',
    categoria: 'calzado',
    subcategoria: 'botas',
    estilo: 'casual',
  ),
  prendaMotor(
    'z-sandalias',
    categoria: 'calzado',
    subcategoria: 'sandalias',
    estilo: 'casual',
  ),
  prendaMotor('chaqueta-1', categoria: 'chaquetas', estilo: 'casual'),
];

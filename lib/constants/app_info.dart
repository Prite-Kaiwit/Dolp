import '../models/geo_location.dart';

const String appName = 'Dolp';
const String appVersion = '1.0.0';
const String appTagline = 'ตลาดมือสองใกล้บ้าน';

/// The team's shared address, shown to everyone on the help page. The contact
/// part stays hidden while this is empty.
const String kTeamEmail = 'kaiwich01@gmail.com';

final GeoLocation kDefaultCenter = GeoLocation(12.6112, 102.1031);
const List<double> kRadiusOptionsKm = [1, 3, 5, 10];
const double kDefaultRadiusKm = 5;

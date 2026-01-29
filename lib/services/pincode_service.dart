import 'dart:convert';
import 'package:http/http.dart' as http;

/// Service for Indian Postal PIN code lookups
/// Uses the free postalpincode.in API (no API key required)
class PincodeService {
  static const String _baseUrl = 'https://api.postalpincode.in';

  /// Lookup city and state by PIN code
  /// Returns PostalInfo if found, null if invalid PIN or error
  static Future<PostalInfo?> lookupByPincode(String pincode) async {
    try {
      // Validate PIN format (6 digits)
      if (pincode.length != 6 || !RegExp(r'^\d{6}$').hasMatch(pincode)) {
        return null;
      }

      final url = Uri.parse('$_baseUrl/pincode/$pincode');
      final response = await http.get(url);

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        
        // Check if API returned valid data
        if (data[0]['Status'] == 'Success' && data[0]['PostOffice'] != null) {
          final postOffice = data[0]['PostOffice'][0];
          return PostalInfo(
            pincode: pincode,
            city: postOffice['District'] ?? postOffice['Block'] ?? '',
            state: postOffice['State'] ?? '',
            postOfficeName: postOffice['Name'] ?? '',
            division: postOffice['Division'] ?? '',
            region: postOffice['Region'] ?? '',
          );
        }
      }
      return null;
    } catch (e) {
      print('Error looking up PIN code: $e');
      return null;
    }
  }

  /// Search for PIN codes by city name
  /// Returns list of matching postal areas
  static Future<List<PostalArea>> searchByCity(String cityName) async {
    try {
      if (cityName.trim().isEmpty) return [];

      final url = Uri.parse('$_baseUrl/postoffice/$cityName');
      final response = await http.get(url);

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        
        if (data[0]['Status'] == 'Success' && data[0]['PostOffice'] != null) {
          final postOffices = data[0]['PostOffice'] as List;
          
          // Group by PIN code to avoid duplicates
          final Map<String, PostalArea> areaMap = {};
          
          for (var office in postOffices) {
            final pincode = office['Pincode']?.toString() ?? '';
            if (pincode.isNotEmpty) {
              areaMap[pincode] = PostalArea(
                pincode: pincode,
                areaName: office['Name'] ?? '',
                city: office['District'] ?? office['Block'] ?? cityName,
                state: office['State'] ?? '',
                division: office['Division'] ?? '',
              );
            }
          }
          
          return areaMap.values.toList()..sort((a, b) => a.pincode.compareTo(b.pincode));
        }
      }
      return [];
    } catch (e) {
      print('Error searching by city: $e');
      return [];
    }
  }

  /// Get all Indian states
  static List<String> getIndianStates() {
    return [
      'Andaman and Nicobar Islands',
      'Andhra Pradesh',
      'Arunachal Pradesh',
      'Assam',
      'Bihar',
      'Chandigarh',
      'Chhattisgarh',
      'Dadra and Nagar Haveli and Daman and Diu',
      'Delhi',
      'Goa',
      'Gujarat',
      'Haryana',
      'Himachal Pradesh',
      'Jammu and Kashmir',
      'Jharkhand',
      'Karnataka',
      'Kerala',
      'Ladakh',
      'Lakshadweep',
      'Madhya Pradesh',
      'Maharashtra',
      'Manipur',
      'Meghalaya',
      'Mizoram',
      'Nagaland',
      'Odisha',
      'Puducherry',
      'Punjab',
      'Rajasthan',
      'Sikkim',
      'Tamil Nadu',
      'Telangana',
      'Tripura',
      'Uttar Pradesh',
      'Uttarakhand',
      'West Bengal',
    ];
  }

  /// Get major cities/districts for a given state
  /// Note: Users can also type custom city names
  static List<String> getCitiesByState(String state) {
    final citiesMap = {
      'Andhra Pradesh': ['Visakhapatnam', 'Vijayawada', 'Guntur', 'Nellore', 'Kurnool', 'Tirupati', 'Kakinada', 'Rajahmundry'],
      'Arunachal Pradesh': ['Itanagar', 'Naharlagun', 'Pasighat', 'Tawang'],
      'Assam': ['Guwahati', 'Silchar', 'Dibrugarh', 'Jorhat', 'Nagaon', 'Tinsukia'],
      'Bihar': ['Patna', 'Gaya', 'Bhagalpur', 'Muzaffarpur', 'Darbhanga', 'Purnia', 'Bihar Sharif'],
      'Chhattisgarh': ['Raipur', 'Bhilai', 'Bilaspur', 'Korba', 'Durg', 'Raigarh'],
      'Delhi': ['Central Delhi', 'East Delhi', 'New Delhi', 'North Delhi', 'North East Delhi', 'North West Delhi', 'Shahdara', 'South Delhi', 'South East Delhi', 'South West Delhi', 'West Delhi'],
      'Goa': ['Panaji', 'Margao', 'Vasco da Gama', 'Mapusa', 'Ponda'],
      'Gujarat': ['Ahmedabad', 'Surat', 'Vadodara', 'Rajkot', 'Bhavnagar', 'Jamnagar', 'Gandhinagar', 'Anand'],
      'Haryana': ['Faridabad', 'Gurgaon', 'Rohtak', 'Hisar', 'Panipat', 'Karnal', 'Ambala', 'Sonipat'],
      'Himachal Pradesh': ['Shimla', 'Dharamshala', 'Solan', 'Mandi', 'Kullu', 'Hamirpur'],
      'Jammu and Kashmir': ['Srinagar', 'Jammu', 'Anantnag', 'Baramulla', 'Udhampur'],
      'Jharkhand': ['Ranchi', 'Jamshedpur', 'Dhanbad', 'Bokaro', 'Deoghar', 'Hazaribagh'],
      'Karnataka': ['Bengaluru', 'Mysuru', 'Mangaluru', 'Hubballi', 'Belagavi', 'Davanagere', 'Ballari', 'Tumakuru'],
      'Kerala': ['Thiruvananthapuram', 'Kochi', 'Kozhikode', 'Thrissur', 'Kollam', 'Kannur', 'Kottayam', 'Alappuzha'],
      'Madhya Pradesh': ['Indore', 'Bhopal', 'Jabalpur', 'Gwalior', 'Ujjain', 'Sagar', 'Dewas', 'Ratlam'],
      'Maharashtra': ['Mumbai', 'Pune', 'Nagpur', 'Thane', 'Nashik', 'Aurangabad', 'Solapur', 'Amravati', 'Kolhapur', 'Navi Mumbai'],
      'Manipur': ['Imphal', 'Thoubal', 'Bishnupur'],
      'Meghalaya': ['Shillong', 'Tura', 'Jowai'],
      'Mizoram': ['Aizawl', 'Lunglei', 'Champhai'],
      'Nagaland': ['Kohima', 'Dimapur', 'Mokokchung'],
      'Odisha': ['Bhubaneswar', 'Cuttack', 'Rourkela', 'Berhampur', 'Sambalpur', 'Puri', 'Balasore'],
      'Punjab': ['Ludhiana', 'Amritsar', 'Jalandhar', 'Patiala', 'Bathinda', 'Mohali', 'Pathankot'],
      'Rajasthan': ['Jaipur', 'Jodhpur', 'Kota', 'Bikaner', 'Ajmer', 'Udaipur', 'Bhilwara', 'Alwar'],
      'Tamil Nadu': ['Chennai', 'Coimbatore', 'Madurai', 'Tiruchirappalli', 'Salem', 'Tiruppur', 'Erode', 'Vellore', 'Tirunelveli'],
      'Telangana': ['Hyderabad', 'Warangal', 'Nizamabad', 'Karimnagar', 'Khammam', 'Ramagundam'],
      'Tripura': ['Agartala', 'Udaipur', 'Dharmanagar'],
      'Uttar Pradesh': ['Lucknow', 'Kanpur', 'Ghaziabad', 'Agra', 'Varanasi', 'Meerut', 'Allahabad', 'Bareilly', 'Aligarh', 'Noida'],
      'Uttarakhand': ['Dehradun', 'Haridwar', 'Roorkee', 'Haldwani', 'Rudrapur'],
      'West Bengal': ['Kolkata', 'Howrah', 'Durgapur', 'Asansol', 'Siliguri', 'Bardhaman', 'Malda'],
      'Chandigarh': ['Chandigarh'],
      'Puducherry': ['Puducherry', 'Karaikal', 'Mahe', 'Yanam'],
      'Andaman and Nicobar Islands': ['Port Blair'],
      'Dadra and Nagar Haveli and Daman and Diu': ['Daman', 'Diu', 'Silvassa'],
      'Lakshadweep': ['Kavaratti'],
      'Ladakh': ['Leh', 'Kargil'],
      'Sikkim': ['Gangtok', 'Namchi', 'Mangan'],
    };

    return citiesMap[state] ?? [];
  }
}

/// Postal information for a PIN code
class PostalInfo {
  final String pincode;
  final String city;
  final String state;
  final String postOfficeName;
  final String division;
  final String region;

  PostalInfo({
    required this.pincode,
    required this.city,
    required this.state,
    required this.postOfficeName,
    required this.division,
    required this.region,
  });

  @override
  String toString() => '$city, $state - $pincode';
}

/// Represents a postal area with PIN code
class PostalArea {
  final String pincode;
  final String areaName;
  final String city;
  final String state;
  final String division;

  PostalArea({
    required this.pincode,
    required this.areaName,
    required this.city,
    required this.state,
    required this.division,
  });

  @override
  String toString() => '$pincode - $areaName';
  
  String get displayText => '$areaName ($pincode)';
}

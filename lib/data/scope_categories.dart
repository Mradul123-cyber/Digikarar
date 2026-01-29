/// Scope of Work Categories and Templates
/// Real-world job categories with customizable scope options

class ScopeCategory {
  final String id;
  final String name;
  final String icon;
  final List<ScopeTemplate> templates;

  const ScopeCategory({
    required this.id,
    required this.name,
    required this.icon,
    required this.templates,
  });
}

class ScopeTemplate {
  final String id;
  final String template; // e.g., "Install {qty} ceiling fans"
  final int defaultQty;
  final String unit; // e.g., "fans", "rooms", "sqft"

  const ScopeTemplate({
    required this.id,
    required this.template,
    this.defaultQty = 1,
    this.unit = 'items',
  });

  /// Generate display text with quantity
  String getText(int qty) {
    return template.replaceAll('{qty}', qty.toString());
  }
}

/// All available scope categories
class ScopeCategories {
  static const List<ScopeCategory> all = [
    ScopeCategory(
      id: 'plumbing',
      name: 'Plumbing Work',
      icon: '🔧',
      templates: [
        ScopeTemplate(
          id: 'fix_tap',
          template: 'Fix {qty} tap(s)',
          defaultQty: 1,
          unit: 'taps',
        ),
        ScopeTemplate(
          id: 'install_pipe',
          template: 'Install pipeline ({qty} feet)',
          defaultQty: 10,
          unit: 'feet',
        ),
        ScopeTemplate(
          id: 'bathroom_fitting',
          template: 'Complete bathroom fitting ({qty} bathroom)',
          defaultQty: 1,
          unit: 'bathrooms',
        ),
        ScopeTemplate(
          id: 'water_tank',
          template: 'Install water tank ({qty} tank)',
          defaultQty: 1,
          unit: 'tanks',
        ),
        ScopeTemplate(
          id: 'drainage',
          template: 'Fix drainage/sewage ({qty} point)',
          defaultQty: 1,
          unit: 'points',
        ),
      ],
    ),
    
    ScopeCategory(
      id: 'electrical',
      name: 'Electrical Work',
      icon: '⚡',
      templates: [
        ScopeTemplate(
          id: 'ceiling_fan',
          template: 'Install {qty} ceiling fan(s)',
          defaultQty: 1,
          unit: 'fans',
        ),
        ScopeTemplate(
          id: 'light_fixture',
          template: 'Install {qty} light fixture(s)',
          defaultQty: 2,
          unit: 'lights',
        ),
        ScopeTemplate(
          id: 'switch_board',
          template: 'Install/repair {qty} switchboard(s)',
          defaultQty: 1,
          unit: 'boards',
        ),
        ScopeTemplate(
          id: 'wiring',
          template: 'Complete wiring for {qty} room(s)',
          defaultQty: 1,
          unit: 'rooms',
        ),
        ScopeTemplate(
          id: 'ac_installation',
          template: 'Install {qty} AC unit(s)',
          defaultQty: 1,
          unit: 'units',
        ),
        ScopeTemplate(
          id: 'mcb_board',
          template: 'Install MCB/distribution board ({qty})',
          defaultQty: 1,
          unit: 'boards',
        ),
      ],
    ),
    
    ScopeCategory(
      id: 'painting',
      name: 'Painting Work',
      icon: '🎨',
      templates: [
        ScopeTemplate(
          id: 'room_paint',
          template: 'Paint {qty} room(s) (interior)',
          defaultQty: 1,
          unit: 'rooms',
        ),
        ScopeTemplate(
          id: 'exterior_paint',
          template: 'Exterior painting ({qty} sqft)',
          defaultQty: 500,
          unit: 'sqft',
        ),
        ScopeTemplate(
          id: 'wall_putty',
          template: 'Wall putty ({qty} sqft)',
          defaultQty: 200,
          unit: 'sqft',
        ),
        ScopeTemplate(
          id: 'waterproof',
          template: 'Waterproofing ({qty} sqft)',
          defaultQty: 100,
          unit: 'sqft',
        ),
        ScopeTemplate(
          id: 'texture',
          template: 'Texture painting ({qty} wall)',
          defaultQty: 1,
          unit: 'walls',
        ),
      ],
    ),
    
    ScopeCategory(
      id: 'construction',
      name: 'Construction & Renovation',
      icon: '🏗️',
      templates: [
        ScopeTemplate(
          id: 'wall_construct',
          template: 'Construct brick wall ({qty} feet)',
          defaultQty: 10,
          unit: 'feet',
        ),
        ScopeTemplate(
          id: 'flooring',
          template: 'Tile/marble flooring ({qty} sqft)',
          defaultQty: 200,
          unit: 'sqft',
        ),
        ScopeTemplate(
          id: 'false_ceiling',
          template: 'False ceiling ({qty} sqft)',
          defaultQty: 100,
          unit: 'sqft',
        ),
        ScopeTemplate(
          id: 'door_window',
          template: 'Install {qty} door(s)/window(s)',
          defaultQty: 1,
          unit: 'units',
        ),
        ScopeTemplate(
          id: 'plastering',
          template: 'Wall plastering ({qty} sqft)',
          defaultQty: 200,
          unit: 'sqft',
        ),
      ],
    ),
    
    ScopeCategory(
      id: 'cleaning',
      name: 'Cleaning Services',
      icon: '🧹',
      templates: [
        ScopeTemplate(
          id: 'deep_clean',
          template: 'Deep cleaning ({qty} room)',
          defaultQty: 1,
          unit: 'rooms',
        ),
        ScopeTemplate(
          id: 'bathroom_clean',
          template: 'Bathroom deep clean ({qty})',
          defaultQty: 1,
          unit: 'bathrooms',
        ),
        ScopeTemplate(
          id: 'kitchen_clean',
          template: 'Kitchen deep clean ({qty})',
          defaultQty: 1,
          unit: 'kitchens',
        ),
        ScopeTemplate(
          id: 'post_construction',
          template: 'Post-construction cleanup ({qty} sqft)',
          defaultQty: 500,
          unit: 'sqft',
        ),
        ScopeTemplate(
          id: 'water_tank_clean',
          template: 'Water tank cleaning ({qty})',
          defaultQty: 1,
          unit: 'tanks',
        ),
      ],
    ),
    
    ScopeCategory(
      id: 'carpentry',
      name: 'Carpentry Work',
      icon: '🪚',
      templates: [
        ScopeTemplate(
          id: 'furniture_repair',
          template: 'Repair {qty} furniture item(s)',
          defaultQty: 1,
          unit: 'items',
        ),
        ScopeTemplate(
          id: 'cabinet',
          template: 'Make/install {qty} cabinet(s)',
          defaultQty: 1,
          unit: 'cabinets',
        ),
        ScopeTemplate(
          id: 'door_repair',
          template: 'Repair {qty} door(s)',
          defaultQty: 1,
          unit: 'doors',
        ),
        ScopeTemplate(
          id: 'wardrobe',
          template: 'Make wardrobe ({qty} feet)',
          defaultQty: 6,
          unit: 'feet',
        ),
        ScopeTemplate(
          id: 'bed',
          template: 'Make {qty} bed(s)/cot(s)',
          defaultQty: 1,
          unit: 'beds',
        ),
      ],
    ),
    
    ScopeCategory(
      id: 'appliance',
      name: 'Appliance Repair/Install',
      icon: '🔌',
      templates: [
        ScopeTemplate(
          id: 'ac_service',
          template: 'AC servicing ({qty} unit)',
          defaultQty: 1,
          unit: 'units',
        ),
        ScopeTemplate(
          id: 'geyser',
          template: 'Install/repair geyser ({qty})',
          defaultQty: 1,
          unit: 'geysers',
        ),
        ScopeTemplate(
          id: 'chimney',
          template: 'Install kitchen chimney ({qty})',
          defaultQty: 1,
          unit: 'chimneys',
        ),
        ScopeTemplate(
          id: 'washing_machine',
          template: 'Install/repair washing machine ({qty})',
          defaultQty: 1,
          unit: 'machines',
        ),
        ScopeTemplate(
          id: 'refrigerator',
          template: 'Repair refrigerator ({qty})',
          defaultQty: 1,
          unit: 'fridges',
        ),
      ],
    ),
    
    ScopeCategory(
      id: 'transport',
      name: 'Transportation & Moving',
      icon: '🚛',
      templates: [
        ScopeTemplate(
          id: 'household_move',
          template: 'Household shifting ({qty} BHK)',
          defaultQty: 1,
          unit: 'BHK',
        ),
        ScopeTemplate(
          id: 'office_move',
          template: 'Office relocation ({qty} items)',
          defaultQty: 10,
          unit: 'items',
        ),
        ScopeTemplate(
          id: 'vehicle_move',
          template: 'Vehicle transportation ({qty})',
          defaultQty: 1,
          unit: 'vehicles',
        ),
        ScopeTemplate(
          id: 'furniture_move',
          template: 'Furniture moving ({qty} pieces)',
          defaultQty: 5,
          unit: 'pieces',
        ),
        ScopeTemplate(
          id: 'packing',
          template: 'Packing services ({qty} rooms)',
          defaultQty: 1,
          unit: 'rooms',
        ),
      ],
    ),
    
    ScopeCategory(
      id: 'general',
      name: 'General/Other Work',
      icon: '🛠️',
      templates: [
        ScopeTemplate(
          id: 'labor_only',
          template: 'Labor/service only ({qty} days)',
          defaultQty: 1,
          unit: 'days',
        ),
        ScopeTemplate(
          id: 'materials',
          template: 'Materials to be supplied by worker',
          defaultQty: 1,
          unit: '',
        ),
        ScopeTemplate(
          id: 'tools',
          template: 'Worker brings own tools/equipment',
          defaultQty: 1,
          unit: '',
        ),
        ScopeTemplate(
          id: 'cleanup',
          template: 'Site cleanup after work completion',
          defaultQty: 1,
          unit: '',
        ),
      ],
    ),
  ];

  /// Get category by ID
  static ScopeCategory? getById(String id) {
    try {
      return all.firstWhere((cat) => cat.id == id);
    } catch (e) {
      return null;
    }
  }
}

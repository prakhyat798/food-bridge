/**
 * FoodBridge Data Layer & App State Bridge
 * Static sample data for the showcase website. Live Supabase sync is pending.
 */

const FoodBridgeData = {
  stats: {
    mealsRescued: 12840,
    ngosCount: 48,
    activeRiders: 124,
    co2OffsetKg: 5420,
    activeMissions: 14
  },

  ngos: [
    {
      id: 'ngo-1',
      name: 'Helping Hands Foundation',
      category: 'Cooked Meals',
      distance: '3.4 km',
      peopleNeeded: 100,
      requiredBy: 'Before 7:00 PM',
      urgency: 'High',
      verified: true,
      address: 'Plot 42, Bandra West, Mumbai',
      rating: 4.9
    },
    {
      id: 'ngo-2',
      name: 'City Orphanage & Care',
      category: 'Raw Ingredients',
      distance: '5.1 km',
      peopleNeeded: 40,
      requiredBy: 'Tomorrow Morning',
      urgency: 'Normal',
      verified: true,
      address: '12 Linking Road, Khar, Mumbai',
      rating: 4.8
    },
    {
      id: 'ngo-3',
      name: 'Community Kitchen East',
      category: 'Packaged Food',
      distance: '8.2 km',
      peopleNeeded: 80,
      requiredBy: 'Anytime this week',
      urgency: 'Low',
      verified: true,
      address: 'Sector 5, Chembur, Mumbai',
      rating: 4.7
    },
    {
      id: 'ngo-4',
      name: 'Food for All Trust',
      category: 'Cooked Meals',
      distance: '2.8 km',
      peopleNeeded: 65,
      requiredBy: 'Within 2 hours',
      urgency: 'High',
      verified: true,
      address: 'Shivaji Park, Dadar, Mumbai',
      rating: 5.0
    }
  ],

  activeDonations: [
    {
      id: 'd-101',
      foodName: 'Rice & Lentil Curry',
      category: 'Cooked Meals',
      quantity: '30 Servings',
      condition: 'Freshly Prepared (Hot)',
      status: 'in-transit', // pending, matched, in-transit, delivered
      matchedNgo: 'Helping Hands Foundation',
      riderName: 'Vikram S. (R-201)',
      eta: '14 mins',
      progress: 68
    },
    {
      id: 'd-102',
      foodName: 'Fresh Baked Artisan Breads',
      category: 'Baked Goods',
      quantity: '4 Boxes',
      condition: 'Freshly Baked',
      status: 'matched',
      matchedNgo: 'City Orphanage & Care',
      riderName: 'Assigned: Amit K. (R-108)',
      eta: 'Pickup in 8 mins',
      progress: 35
    },
    {
      id: 'd-103',
      foodName: 'Organic Mixed Vegetables',
      category: 'Raw Ingredients',
      quantity: '15 kg',
      condition: 'Cold Storage Preserved',
      status: 'delivered',
      matchedNgo: 'Community Kitchen East',
      riderName: 'Completed by Sunita R. (R-145)',
      eta: 'Delivered',
      progress: 100
    }
  ],

  riderJobs: [
    {
      id: 'j-301',
      title: '50 Cooked Meal Packets',
      donorName: 'The Harvest Kitchen',
      pickupDistance: '1.2 km',
      dropDistance: '4.5 km',
      dropNgo: 'Helping Hands Foundation',
      estTime: '22 mins',
      payout: '₹180',
      urgent: true
    },
    {
      id: 'j-302',
      title: '20 kg Fresh Farm Produce',
      donorName: 'Green Valley Grocers',
      pickupDistance: '3.0 km',
      dropDistance: '2.1 km',
      dropNgo: 'City Orphanage',
      estTime: '18 mins',
      payout: '₹140',
      urgent: false
    }
  ],

  mapNodes: [
    { type: 'donor', name: 'The Harvest Kitchen', lat: 19.0760, lng: 72.8777, label: 'Donor: 50 Meals Ready' },
    { type: 'ngo', name: 'Helping Hands Foundation', lat: 19.0596, lng: 72.8295, label: 'NGO: 100 People Shelter' },
    { type: 'rider', name: 'Rider R-201 (En Route)', lat: 19.0680, lng: 72.8550, label: 'Rider: 14 mins away' },
    { type: 'donor', name: 'Grand Horizon Banquet', lat: 19.0880, lng: 72.8420, label: 'Donor: 120 Servings Event Surplus' },
    { type: 'ngo', name: 'City Orphanage', lat: 19.0620, lng: 72.8380, label: 'NGO: 40 Children' }
  ]
};

// Check local storage bridge to keep synced between sessions
if (localStorage.getItem('foodbridge_web_donations')) {
  try {
    const saved = JSON.parse(localStorage.getItem('foodbridge_web_donations'));
    if (Array.isArray(saved) && saved.length > 0) {
      FoodBridgeData.activeDonations = saved;
    }
  } catch (e) {
    console.warn('Could not parse local storage donations');
  }
}

if (localStorage.getItem('foodbridge_web_requests')) {
  try {
    const saved = JSON.parse(localStorage.getItem('foodbridge_web_requests'));
    if (Array.isArray(saved) && saved.length > 0) {
      FoodBridgeData.ngos = saved;
    }
  } catch (e) {
    console.warn('Could not parse local storage requests');
  }
}

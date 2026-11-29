/**
 * FoodBridge Global Aid Network — Interactive Controller
 * Showcase interactions backed by local sample data
 */

let modalSimRole = 'donor'; // 'donor', 'ngo', 'rider'
let modalSimStep = 1; // 0: posted, 1: matched, 2: inTransit, 3: delivered

document.addEventListener('DOMContentLoaded', () => {
  renderModalPhoneScreen();
  updateRoleDetailsBox();
});

// ─────────────────────────────────────────────────────────────
// Modal Open / Close Handlers
// ─────────────────────────────────────────────────────────────
window.openAppSimulatorModal = function() {
  window.open('http://127.0.0.1:8080/', '_blank', 'noopener');
};

window.closeAppSimulatorModal = function() {
  const modal = document.getElementById('appSimulatorModal');
  if (modal) modal.classList.remove('open');
};

window.openPledgeDonationModal = function() {
  const modal = document.getElementById('pledgeModal');
  if (modal) modal.classList.add('open');
};

window.closePledgeModal = function() {
  const modal = document.getElementById('pledgeModal');
  if (modal) modal.classList.remove('open');
};

window.showWebsiteSignup = function() {
  document.getElementById('websiteAuthHeading').textContent = 'Create your FoodBridge account';
  document.getElementById('websiteAuthIntro').textContent = 'One account works in the website and mobile app.';
  document.getElementById('websiteSignupName').hidden = false;
  document.getElementById('websiteSignupConfirm').hidden = false;
  document.getElementById('websiteSignInAction').hidden = true;
  document.getElementById('websiteSignupAction').hidden = true;
  document.getElementById('websiteCreateAction').hidden = false;
  document.getElementById('websiteBackToSignIn').hidden = false;
  document.getElementById('websiteAuthMessage').textContent = '';
  document.getElementById('websitePassword').autocomplete = 'new-password';
};

window.showWebsiteSignIn = function() {
  document.getElementById('websiteAuthHeading').textContent = 'Sign in with your FoodBridge account';
  document.getElementById('websiteAuthIntro').textContent = 'Use the same email and role as the mobile app.';
  document.getElementById('websiteSignupName').hidden = true;
  document.getElementById('websiteSignupConfirm').hidden = true;
  document.getElementById('websiteSignInAction').hidden = false;
  document.getElementById('websiteSignupAction').hidden = false;
  document.getElementById('websiteCreateAction').hidden = true;
  document.getElementById('websiteBackToSignIn').hidden = true;
  document.getElementById('websiteAuthMessage').textContent = '';
  document.getElementById('websitePassword').autocomplete = 'current-password';
};

// ─────────────────────────────────────────────────────────────
// Role Switcher & Phone Simulator
// ─────────────────────────────────────────────────────────────
window.setModalSimRole = function(role) {
  modalSimRole = role;
  updateRoleDetailsBox();
  renderModalPhoneScreen();
};

function updateRoleDetailsBox() {
  const box = document.getElementById('simRoleDetailsBox');
  const roleTag = document.getElementById('simActiveRoleTag');
  if (!box) return;

  if (modalSimRole === 'donor') {
    if (roleTag) {
      roleTag.textContent = '● Donor Mode';
      roleTag.style.color = '#60A5FA';
    }
    box.innerHTML = `
      <b>💙 Food Donor Console:</b><br>
      Restaurants and food caterers create surplus donations in 3 steps. The intelligent routing system automatically pairs surplus batches with nearby community shelters.
      <ul style="margin: 8px 0 0 16px; color: var(--text-body);">
        <li>Status: <b>Live In-Transit Delivery</b></li>
        <li>Shelf-life priority scoring: <b>High</b></li>
        <li>Current Karma Points: <b>98%</b></li>
      </ul>
    `;
  } else if (modalSimRole === 'ngo') {
    if (roleTag) {
      roleTag.textContent = '● NGO Mode';
      roleTag.style.color = '#34D399';
    }
    box.innerHTML = `
      <b>💚 NGO & Shelter Console:</b><br>
      Verified community centers publish urgent headcounts and receive incoming food matches without tedious manual outreach.
      <ul style="margin: 8px 0 0 16px; color: var(--text-body);">
        <li>Current Meal Need: <b>100 Servings</b></li>
        <li>Matched Kitchen: <b>The Harvest Kitchen</b></li>
        <li>Volunteer Rider: <b>Vikram (R-201) En Route</b></li>
      </ul>
    `;
  } else {
    if (roleTag) {
      roleTag.textContent = '● Rider Mode';
      roleTag.style.color = '#F59E0B';
    }
    box.innerHTML = `
      <b>💛 Volunteer Rider Console:</b><br>
      Volunteers accept hyper-local rescue missions, navigate with offline-ready OpenStreetMap tiles, and verify drop-offs with secure 4-digit OTP.
      <ul style="margin: 8px 0 0 16px; color: var(--text-body);">
        <li>Status: <b>ONLINE & Active</b></li>
        <li>Current Mission: <b>50 Meals (2.4 km)</b></li>
        <li>Security: <b>Pickup & Dropoff OTP Enabled</b></li>
      </ul>
    `;
  }
}

function renderModalPhoneScreen() {
  const container = document.getElementById('modalPhoneScreenContent');
  if (!container) return;

  if (modalSimRole === 'donor') {
    container.innerHTML = `
      <div style="font-weight: 800; font-size: 1.15rem; margin-bottom: 2px;">Good Afternoon 👋</div>
      <div style="font-size: 0.8rem; color: #94A3B8; margin-bottom: 14px;">FoodBridge Donor Dashboard</div>

      <!-- Active Delivery Banner -->
      <div style="background: linear-gradient(135deg, rgba(37,99,235,0.3) 0%, rgba(16,185,129,0.2) 100%); border: 1px solid rgba(59,130,246,0.4); border-radius: 14px; padding: 14px; margin-bottom: 14px;">
        <div style="display: flex; justify-content: space-between; font-size: 0.72rem; font-weight: 700; margin-bottom: 4px;">
          <span style="color: #60A5FA;">● ${modalSimStep >= 3 ? 'DELIVERED' : 'IN TRANSIT'}</span>
          <span style="color: #CBD5E1;">ETA ${modalSimStep >= 3 ? 'Arrived' : '12 mins'}</span>
        </div>
        <div style="font-weight: 800; font-size: 1rem;">Warm Basmati Rice & Curry</div>
        <div style="font-size: 0.75rem; color: #94A3B8; margin-bottom: 10px;">50 Portions · Helping Hands Shelter</div>
        
        <!-- Timeline Steps -->
        <div style="display: flex; justify-content: space-between; font-size: 0.68rem; color: #94A3B8;">
          <span style="color: #34D399;">✓ Posted</span>
          <span style="color: #34D399;">✓ Matched</span>
          <span style="color: ${modalSimStep >= 2 ? '#60A5FA' : '#64748B'}; font-weight: bold;">🛵 In Transit</span>
          <span style="color: ${modalSimStep >= 3 ? '#34D399' : '#64748B'};">${modalSimStep >= 3 ? '✓ Delivered' : '📍 Dropoff'}</span>
        </div>
      </div>

      <!-- Donor Stats Grid -->
      <div style="display: grid; grid-template-columns: 1fr 1fr; gap: 10px;">
        <div style="background: #1E293B; border-radius: 12px; padding: 12px;">
          <div style="font-size: 0.7rem; color: #94A3B8;">Meals Rescued</div>
          <div style="font-size: 1.25rem; font-weight: 800; color: #34D399;">184</div>
        </div>
        <div style="background: #1E293B; border-radius: 12px; padding: 12px;">
          <div style="font-size: 0.7rem; color: #94A3B8;">Karma Score</div>
          <div style="font-size: 1.25rem; font-weight: 800; color: #60A5FA;">4.9 ★</div>
        </div>
      </div>
    `;
  } else if (modalSimRole === 'ngo') {
    container.innerHTML = `
      <div style="font-weight: 800; font-size: 1.15rem; margin-bottom: 2px;">Helping Hands Foundation</div>
      <div style="font-size: 0.8rem; color: #94A3B8; margin-bottom: 14px;">NGO Shelter Console</div>

      <div style="background: linear-gradient(135deg, #107B65 0%, #064E3B 100%); border-radius: 14px; padding: 14px; margin-bottom: 14px;">
        <div style="font-size: 0.72rem; opacity: 0.85;">Shelter Capacity Requirement</div>
        <div style="font-size: 1.35rem; font-weight: 800; margin: 2px 0;">100 Meals Today</div>
        <div style="font-size: 0.75rem; opacity: 0.9;">1 Active Match En Route · Rider Vikram (R-201)</div>
      </div>

      <div style="background: #1E293B; border-radius: 12px; padding: 12px; border-left: 3px solid #10B981;">
        <div style="font-size: 0.72rem; color: #10B981; font-weight: bold;">INCOMING FOOD DELIVERY</div>
        <div style="font-weight: 700; font-size: 0.95rem;">Surplus Meal Packets (50 Portions)</div>
        <div style="font-size: 0.75rem; color: #94A3B8; margin-top: 2px;">Donor: The Harvest Kitchen · ETA 12 mins</div>
      </div>
    `;
  } else {
    container.innerHTML = `
      <div style="display: flex; justify-content: space-between; align-items: center; margin-bottom: 12px;">
        <div>
          <div style="font-weight: 800; font-size: 1.15rem;">Vikram S. (R-201)</div>
          <div style="font-size: 0.75rem; color: #94A3B8;">Volunteer Delivery Fleet</div>
        </div>
        <span style="font-size: 0.7rem; font-weight: 800; color: #10B981; background: rgba(16,185,129,0.15); padding: 4px 10px; border-radius: 9999px;">● ONLINE</span>
      </div>

      <!-- Mini Route Visualization -->
      <div style="background: #1E293B; border-radius: 14px; padding: 14px; margin-bottom: 12px;">
        <div style="font-size: 0.72rem; color: #F59E0B; font-weight: 700;">CURRENT RESCUE MISSION</div>
        <div style="font-weight: 800; font-size: 0.95rem; margin: 2px 0;">50 Prepared Meals</div>
        <div style="font-size: 0.75rem; color: #CBD5E1;">Pickup: The Harvest Kitchen (1.2 km)</div>
        <div style="font-size: 0.75rem; color: #CBD5E1;">Dropoff: Helping Hands Shelter (3.4 km)</div>
        
        <div style="margin-top: 10px; padding-top: 8px; border-top: 1px solid rgba(255,255,255,0.08); display: flex; justify-content: space-between; font-size: 0.75rem;">
          <span>Security OTP: <b>Required</b></span>
          <span style="color: #60A5FA;">Demo Code: 1234</span>
        </div>
      </div>
    `;
  }
}

window.simulateActiveAction = function() {
  modalSimStep = (modalSimStep + 1) % 4;
  renderModalPhoneScreen();
  alert(`State transition applied! Timeline step updated to: ${modalSimStep === 3 ? 'Delivered' : modalSimStep === 2 ? 'In Transit' : 'Matched'}`);
};

window.openProgramDetails = function(type) {
  const details = {
    'anti-poverty': 'Donors can post surplus food on the website or in the app. The same record appears in both places.',
    'family': 'NGOs create meal requests in the app. Donors can match an open request to a pending donation.',
    'teen': 'Riders accept available jobs and update delivery progress. Donors and NGOs see those updates.'
  };
  alert(details[type] || 'Open the live app to explore FoodBridge.');
};

window.setCategoryPillar = function(pillar, el) {
  document.querySelectorAll('.cat-nav-item').forEach(item => item.classList.remove('active'));
  if (el) el.classList.add('active');
};

window.signInFromWebsite = async function() {
  const message = document.getElementById('websiteAuthMessage');
  const resendBtn = document.getElementById('websiteResendEmailAction');
  if (resendBtn) resendBtn.hidden = true;
  try {
    await window.signInFoodBridgeWebsite();
  } catch (error) {
    const text = error.message || 'Could not sign in.';
    message.textContent = text;
    if (resendBtn && text.toLowerCase().includes('not confirmed')) {
      resendBtn.hidden = false;
    }
  }
};

window.createAccountFromWebsite = async function() {
  const message = document.getElementById('websiteAuthMessage');
  try {
    await window.createFoodBridgeWebsiteAccount();
  } catch (error) {
    message.textContent = error.message || 'Could not create the account.';
  }
};

window.handlePledgeSubmit = async function(e) {
  e.preventDefault();
  const live = window.foodBridgeLive;
  if (!live?.configured) {
    alert('The Supabase connection is not configured for this website.');
    return;
  }
  if (!live.user) {
    document.getElementById('websiteAuthPanel').hidden = false;
    document.getElementById('websiteAuthMessage').textContent = 'Sign in first to save this donation.';
    return;
  }
  if (live.role !== 'donor') {
    alert('Sign in with a donor account to post a donation.');
    return;
  }

  const foodName = document.getElementById('pledgeFoodName').value.trim();
  const category = document.getElementById('pledgeCategory').value;
  const quantity = document.getElementById('pledgeQuantity').value;
  const servings = Number(document.getElementById('pledgeServings').value);
  const unit = document.getElementById('pledgeUnit').value;
  try {
    const { error } = await live.client.from('donations').insert({
      id: `d_${crypto.randomUUID()}`,
      user_id: live.user.id,
      food_name: foodName,
      category,
      quantity,
      unit,
      servings,
      condition: 'Freshly Prepared',
      is_urgent: false,
      status: 'pending',
      matched_ngo: null,
      rider_id: null
    });
    if (error) throw error;
    await live.refreshSharedFeed();
  } catch (error) {
    alert(`Donation was not saved: ${error.message || 'Supabase request failed.'}`);
    return;
  }
  closePledgeModal();
  e.target.reset();
  alert(`Donation saved to FoodBridge and shared with the app: ${foodName}`);
};

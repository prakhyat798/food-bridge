/* Shared Supabase client for the FoodBridge website. Uses only the publishable key. */
(function () {
  const config = window.FoodBridgeSupabaseConfig;
  if (!config?.url || !config?.publishableKey || !window.supabase?.createClient) {
    window.foodBridgeLive = { configured: false, user: null };
    return;
  }

  const client = window.supabase.createClient(config.url, config.publishableKey);
  window.foodBridgeLive = { configured: true, client, user: null, role: null };
  let realtimeChannel = null;

  const escapeHtml = (value) => String(value ?? '').replace(/[&<>"']/g, (c) => ({
    '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;'
  })[c]);

  function formatAuthError(error) {
    const msg = String(error?.message || error || 'Authentication failed.');
    const lower = msg.toLowerCase();
    if (lower.includes('email not confirmed')) {
      return 'Email not confirmed yet. Check inbox/spam, or disable "Confirm email" in Supabase Dashboard → Auth → Providers → Email.';
    }
    if (lower.includes('rate limit') || lower.includes('over_email_send_rate_limit')) {
      return 'Supabase email rate limit reached (2/hour on default mailer). Disable "Confirm email" or configure Custom SMTP in Supabase Dashboard.';
    }
    if (lower.includes('invalid login credentials')) {
      return 'Invalid email or password.';
    }
    return msg;
  }

  function ensureRealtimeSubscription() {
    if (realtimeChannel || !window.foodBridgeLive.user || typeof client.channel !== 'function') return;
    realtimeChannel = client
      .channel('foodbridge-website-sync')
      .on('postgres_changes', { event: '*', schema: 'public', table: 'donations' }, () => { void refreshSharedFeed(); })
      .on('postgres_changes', { event: '*', schema: 'public', table: 'ngo_requests' }, () => { void refreshSharedFeed(); })
      .on('postgres_changes', { event: '*', schema: 'public', table: 'rider_jobs' }, () => { void refreshSharedFeed(); })
      .subscribe();
  }

  function clearRealtimeSubscription() {
    if (realtimeChannel && typeof client.removeChannel === 'function') {
      void client.removeChannel(realtimeChannel);
    }
    realtimeChannel = null;
  }

  async function refreshSharedFeed() {
    const host = document.getElementById('liveSyncFeed');
    const syncStamp = document.getElementById('liveSyncTimestamp');
    if (!host || !window.foodBridgeLive.user) return;
    if (!host.children.length) {
      host.innerHTML = '<p>Loading shared FoodBridge activity…</p>';
    }
    try {
      const [donationResult, requestResult, jobResult] = await Promise.all([
        client.from('donations').select('id,food_name,category,quantity,unit,servings,status,matched_ngo,posted_at').order('posted_at', { ascending: false }).limit(12),
        client.from('ngo_requests').select('id,ngo_name,category,people_count,required_by,urgency,status,created_at').order('created_at', { ascending: false }).limit(12),
        client.from('rider_jobs').select('id,donation_id,food_quantity,ngo_name,status,created_at').order('created_at', { ascending: false }).limit(12)
      ]);
      if (donationResult.error) throw donationResult.error;
      if (requestResult.error) throw requestResult.error;
      if (jobResult.error) throw jobResult.error;

      const donations = donationResult.data || [];
      const requests = requestResult.data || [];
      const jobs = jobResult.data || [];
      const rows = [
        ...donations.map((d) => {
          const unit = Number(d.quantity) === 1
            ? ({ items: 'item', boxes: 'box', servings: 'serving' }[d.unit] || d.unit)
            : d.unit;
          const servingLabel = d.servings === 1 ? 'serving' : 'servings';
          const matchedText = d.matched_ngo ? ` · ${escapeHtml(d.matched_ngo)}` : '';
          return `<article class="sync-feed-card"><strong>${escapeHtml(d.food_name)}</strong><span>${escapeHtml(d.quantity)} ${escapeHtml(unit)} · ${d.servings} ${servingLabel}</span><small>Donation · ${escapeHtml(d.status)}${matchedText}</small></article>`;
        }),
        ...requests.map((r) => `<article class="sync-feed-card"><strong>${escapeHtml(r.ngo_name)}</strong><span>${r.people_count} people · ${escapeHtml(r.category)}</span><small>Request · ${escapeHtml(r.status)}</small></article>`),
        ...jobs.map((j) => `<article class="sync-feed-card"><strong>${escapeHtml(j.food_quantity)}</strong><span>Delivery to ${escapeHtml(j.ngo_name)}</span><small>Rider job · ${escapeHtml(j.status)}</small></article>`)
      ];
      host.innerHTML = rows.length ? rows.join('') : '<p>No shared donations or requests yet. New records will appear here.</p>';
      if (syncStamp) {
        syncStamp.textContent = `Live sync active · updated ${new Date().toLocaleTimeString()}`;
      }
      window.dispatchEvent(new CustomEvent('foodbridge:feed-updated', { detail: { donations, requests, jobs } }));
    } catch (error) {
      console.error('FoodBridge shared feed failed:', error);
      host.innerHTML = '<p>Could not load shared activity. Check that this account is signed in and its FoodBridge profile is set up.</p>';
    }
  }
  window.foodBridgeLive.refreshSharedFeed = refreshSharedFeed;

  async function loadProfile(user) {
    const status = document.getElementById('websiteAuthStatus');
    const signInButton = document.getElementById('websiteSignInButton');
    const signOutButton = document.getElementById('websiteSignOutButton');
    const syncStamp = document.getElementById('liveSyncTimestamp');
    if (!user) {
      clearRealtimeSubscription();
      window.foodBridgeLive.user = null;
      window.foodBridgeLive.role = null;
      window.foodBridgeLive.verified = null;
      window.foodBridgeLive.isAdmin = false;
      window.foodBridgeWorkspace?.clear?.();
      const feed = document.getElementById('liveSyncFeed');
      if (feed) feed.innerHTML = '<p>Sign in to load shared FoodBridge activity.</p>';
      if (syncStamp) syncStamp.textContent = '';
      if (signInButton) signInButton.hidden = false;
      if (signOutButton) signOutButton.hidden = true;
      const authPanel = document.getElementById('websiteAuthPanel');
      if (authPanel) {
        authPanel.hidden = false;
        authPanel.querySelectorAll('input, select, button').forEach((field) => { field.disabled = false; });
      }
      if (status) status.textContent = 'Not signed in — sign in with the same email account as the app to see shared activity.';
      return;
    }
    if (signInButton) signInButton.hidden = true;
    if (signOutButton) signOutButton.hidden = false;
    const authPanel = document.getElementById('websiteAuthPanel');
    if (authPanel) {
      authPanel.hidden = true;
      authPanel.querySelectorAll('input, select, button').forEach((field) => { field.disabled = true; });
    }
    window.foodBridgeLive.user = user;
    window.foodBridgeLive.verified = null;
    try {
      let { data, error } = await client.from('profiles').select('role,verified').eq('id', user.id).maybeSingle();
      if (error && error.code === '42703') {
        // The verification migration is not applied yet; fall back to role only.
        ({ data, error } = await client.from('profiles').select('role').eq('id', user.id).maybeSingle());
      }
      if (error) throw error;
      if (data && typeof data.verified === 'boolean') window.foodBridgeLive.verified = data.verified;
      if (!data) {
        const pendingRole = window.localStorage.getItem('foodbridge_pending_role')
          || user.user_metadata?.role
          || document.getElementById('websiteRole')?.value
          || 'donor';
        if (pendingRole) {
          const fullName = user.user_metadata?.full_name || user.email?.split('@')[0] || 'FoodBridge user';
          const { error: insertError } = await client.from('profiles').insert({ id: user.id, role: pendingRole, email: user.email, full_name: fullName });
          if (insertError && insertError.code !== '23505') throw insertError;
          if (insertError) {
            const { data: savedProfile, error: lookupError } = await client.from('profiles').select('role').eq('id', user.id).single();
            if (lookupError) throw lookupError;
            window.foodBridgeLive.role = savedProfile.role;
          } else {
            window.foodBridgeLive.role = pendingRole;
            window.foodBridgeLive.verified = false;
          }
          window.localStorage.removeItem('foodbridge_pending_role');
        }
      } else {
        window.foodBridgeLive.role = data.role;
        window.localStorage.removeItem('foodbridge_pending_role');
      }
    } catch (error) {
      console.error('FoodBridge profile lookup failed:', error);
    }
    try {
      const { data: isAdmin, error: adminError } = await client.rpc('is_foodbridge_admin');
      window.foodBridgeLive.isAdmin = !adminError && isAdmin === true;
    } catch (error) {
      window.foodBridgeLive.isAdmin = false;
    }
    if (status) status.textContent = `Connected to shared Supabase data · signed in as ${user.email || 'user'} (${window.foodBridgeLive.role || 'profile pending'}${window.foodBridgeLive.isAdmin ? ', admin' : ''})`;
    ensureRealtimeSubscription();
    await refreshSharedFeed();
  }

  window.signInFoodBridgeWebsite = async function () {
    const email = document.getElementById('websiteEmail').value.trim().toLowerCase();
    const password = document.getElementById('websitePassword').value;
    const role = document.getElementById('websiteRole').value;
    if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)) throw new Error('Enter a valid email address.');
    if (password.length < 6) throw new Error('Enter a password of at least 6 characters.');
    window.localStorage.setItem('foodbridge_pending_role', role);
    const { error } = await client.auth.signInWithPassword({ email, password });
    if (error) {
      window.localStorage.removeItem('foodbridge_pending_role');
      throw new Error(formatAuthError(error));
    }
    await loadProfile((await client.auth.getUser()).data.user);
    if (window.foodBridgeLive.role && window.foodBridgeLive.role !== role) {
      document.getElementById('websiteRole').value = window.foodBridgeLive.role;
    }
    if (typeof window.closePledgeModal === 'function') window.closePledgeModal();
  };

  window.createFoodBridgeWebsiteAccount = async function () {
    const fullName = document.getElementById('websiteFullName').value.trim();
    const email = document.getElementById('websiteEmail').value.trim().toLowerCase();
    const password = document.getElementById('websitePassword').value;
    const confirmation = document.getElementById('websiteConfirmPassword').value;
    const role = document.getElementById('websiteRole').value;
    if (!fullName) throw new Error('Enter your full name.');
    if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)) throw new Error('Enter a valid email address.');
    if (password.length < 6) throw new Error('Enter a password of at least 6 characters.');
    if (password !== confirmation) throw new Error('Passwords do not match.');
    window.localStorage.setItem('foodbridge_pending_role', role);
    const { data, error } = await client.auth.signUp({
      email,
      password,
      options: {
        emailRedirectTo: `${window.location.origin}/`,
        data: { full_name: fullName, role }
      }
    });
    if (error) {
      window.localStorage.removeItem('foodbridge_pending_role');
      throw new Error(formatAuthError(error));
    }
    if (data.session?.user) {
      await loadProfile(data.session.user);
      if (typeof window.closePledgeModal === 'function') window.closePledgeModal();
    } else {
      const resendBtn = document.getElementById('websiteResendEmailAction');
      if (resendBtn) resendBtn.hidden = false;
      document.getElementById('websiteAuthMessage').textContent =
        'Confirmation link sent (if SMTP/email is configured). Check inbox/spam, or turn off "Confirm email" in Supabase Dashboard → Auth → Providers → Email for instant login.';
    }
  };

  window.resendFoodBridgeWebsiteEmail = async function () {
    const email = document.getElementById('websiteEmail').value.trim().toLowerCase();
    const msg = document.getElementById('websiteAuthMessage');
    if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)) {
      if (msg) msg.textContent = 'Enter your email address above first.';
      return;
    }
    const { error } = await client.auth.resend({ type: 'signup', email });
    if (error) {
      if (msg) msg.textContent = formatAuthError(error);
    } else if (msg) {
      msg.textContent = `Confirmation email resent to ${email}.`;
    }
  };

  window.signOutFoodBridgeWebsite = async function () {
    const { error } = await client.auth.signOut();
    if (error) throw error;
    await loadProfile(null);
    const status = document.getElementById('websiteAuthStatus');
    if (status) status.textContent = 'Signed out';
  };

  window.addEventListener('DOMContentLoaded', async () => {
    if (!window.foodBridgeLive.configured) {
      const status = document.getElementById('websiteAuthStatus');
      if (status) status.textContent = 'Supabase configuration is missing.';
      return;
    }
    await loadProfile((await client.auth.getSession()).data.session?.user || null);
    window.setInterval(refreshSharedFeed, 5000);
    client.auth.onAuthStateChange((_event, session) => { void loadProfile(session?.user || null); });
  });
})();

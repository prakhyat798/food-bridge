/*
 * FoodBridge website workspace: role-based actions for signed-in users.
 *   Donor: match own pending donations to an open NGO request.
 *   NGO:   post requests, edit open ones, mark them fulfilled, see incoming donations.
 *   Rider: accept available jobs and move own jobs through each delivery step.
 * All writes go to the same Supabase tables and rules as the mobile app, so
 * changes appear in the app (and vice versa) through Realtime.
 */
(function () {
  const CATEGORIES = ['Cooked Meals', 'Raw Ingredients', 'Packaged Food', 'Beverages'];
  const URGENCIES = ['Low', 'Normal', 'High'];
  // Same order the mobile app uses (going_to_pickup is optional and skipped).
  const NEXT_STEP = {
    accepted: { status: 'at_pickup', label: 'Arrived at pickup' },
    going_to_pickup: { status: 'at_pickup', label: 'Arrived at pickup' },
    at_pickup: { status: 'in_transit', label: 'Confirm pickup' },
    in_transit: { status: 'at_dropoff', label: 'Arrived at drop-off' },
    at_dropoff: { status: 'delivered', label: 'Confirm delivery' }
  };
  const STATUS_LABEL = {
    available: 'Available', accepted: 'Accepted', going_to_pickup: 'Going to pickup',
    at_pickup: 'At pickup', in_transit: 'In transit', at_dropoff: 'At drop-off',
    delivered: 'Delivered', pending: 'Pending', matched: 'Matched', inTransit: 'In transit',
    open: 'Open', fulfilled: 'Fulfilled'
  };

  const esc = (value) => String(value ?? '').replace(/[&<>"']/g, (c) => ({
    '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;'
  })[c]);
  const label = (status) => STATUS_LABEL[status] || status;
  const options = (list, selected) =>
    list.map((v) => `<option value="${esc(v)}"${v === selected ? ' selected' : ''}>${esc(v)}</option>`).join('');
  const uuid = (prefix) => `${prefix}_${crypto.randomUUID()}`;

  let data = { donations: [], requests: [], jobs: [] };
  let editingRequestId = null;
  let adminAccounts = null;
  let busy = false;
  let loading = false;

  const live = () => window.foodBridgeLive || {};
  const host = () => document.getElementById('workspacePanel');

  function setMessage(text, isError) {
    const el = document.getElementById('workspaceMessage');
    if (!el) return;
    el.textContent = text || '';
    el.classList.toggle('ws-error', Boolean(isError));
  }

  async function load() {
    const { client, user, role } = live();
    if (!client || !user || !role || loading) return;
    loading = true;
    try {
      const [d, r, j] = await Promise.all([
        client.from('donations').select('id,user_id,food_name,quantity,unit,servings,status,matched_ngo,matched_request_id,is_urgent,posted_at').order('posted_at', { ascending: false }),
        client.from('ngo_requests').select('id,user_id,ngo_name,category,people_count,required_by,urgency,notes,status,created_at').order('created_at', { ascending: false }),
        client.from('rider_jobs').select('id,donation_id,assigned_rider_id,food_quantity,ngo_name,pickup_distance,drop_distance,est_time,is_urgent,status,created_at').order('created_at', { ascending: false })
      ]);
      for (const res of [d, r, j]) if (res.error) throw res.error;
      data = { donations: d.data || [], requests: r.data || [], jobs: j.data || [] };
      if (live().isAdmin) {
        const accounts = await client.rpc('admin_list_accounts');
        adminAccounts = accounts.error ? null : (accounts.data || []);
      } else {
        adminAccounts = null;
      }
      render();
    } catch (error) {
      console.error('FoodBridge workspace load failed:', error);
      setMessage('Could not load your workspace. Try REFRESH SYNC.', true);
    } finally {
      loading = false;
    }
  }

  // ───────────────────────── Rendering ─────────────────────────
  function render() {
    const el = host();
    if (!el) return;
    const { user, role } = live();
    if (!user) {
      el.innerHTML = '<p>Sign in to post, match and deliver food from the website.</p>';
      return;
    }
    if (!role) {
      el.innerHTML = '<p>Your FoodBridge profile is still being set up. Refresh in a moment.</p>';
      return;
    }
    if ((role === 'ngo' || role === 'rider') && live().verified === false) {
      el.innerHTML = renderAdmin() + `
        <div class="ws-card ws-pending">
          <strong>Awaiting verification</strong>
          <span>Your ${role === 'ngo' ? 'NGO' : 'rider'} account is waiting for admin approval.
            ${role === 'ngo' ? 'Posting and editing requests' : 'Accepting and delivering jobs'} unlocks once it is verified.</span>
          <button type="button" class="ws-btn ws-ghost" data-action="recheck">Check again</button>
        </div>`;
      return;
    }
    // Keep the edit form open while typing; Realtime refreshes must not wipe it.
    if (editingRequestId && el.querySelector('form[data-form="edit-request"]')) return;
    const body = role === 'ngo' ? renderNgo(user.id) : role === 'rider' ? renderRider(user.id) : renderDonor(user.id);
    el.innerHTML = renderAdmin() + body;
  }

  function renderAdmin() {
    if (!live().isAdmin) return '';
    if (!adminAccounts) {
      return '<div class="ws-admin"><h4>Admin · account approvals</h4><p class="ws-empty">Loading accounts…</p></div>';
    }
    const card = (a) => {
      const name = a.full_name || a.email || 'Unnamed account';
      const joined = a.created_at ? new Date(a.created_at).toLocaleDateString() : '';
      const details = [a.role === 'ngo' ? 'NGO' : 'Rider', a.organization_name, joined && `joined ${joined}`]
        .filter(Boolean).map(esc).join(' · ');
      return `
        <article class="ws-card">
          <strong>${esc(name)}</strong>
          ${a.email ? `<span>${esc(a.email)}</span>` : ''}
          <span>${details}</span>
          <small class="ws-badge ${a.verified ? '' : 'ws-urgent'}">${a.verified ? 'Approved' : 'Awaiting approval'}</small>
          <button type="button" class="ws-btn${a.verified ? ' ws-ghost' : ''}" data-action="${a.verified ? 'revoke' : 'approve'}" data-user="${esc(a.id)}" data-name="${esc(name)}">${a.verified ? 'Revoke' : 'Approve'}</button>
        </article>`;
    };
    const pending = adminAccounts.filter((a) => !a.verified);
    const approved = adminAccounts.filter((a) => a.verified);
    return `
      <div class="ws-admin">
        <h4>Admin · account approvals</h4>
        ${pending.length ? `<div class="ws-grid">${pending.map(card).join('')}</div>` : '<p class="ws-empty">No accounts waiting for approval.</p>'}
        ${approved.length ? `<details><summary>Approved accounts (${approved.length})</summary><div class="ws-grid">${approved.map(card).join('')}</div></details>` : ''}
      </div>`;
  }

  function renderDonor(uid) {
    const mine = data.donations.filter((d) => d.user_id === uid);
    const pending = mine.filter((d) => d.status === 'pending' && !d.matched_ngo);
    const open = data.requests.filter((r) => r.status === 'open');
    const requestOptions = open.map((r) =>
      `<option value="${esc(r.id)}">${esc(r.ngo_name)} · ${esc(r.category)} · ${r.people_count} people · ${esc(r.urgency)}</option>`).join('');

    const pendingCards = pending.length
      ? pending.map((d) => `
        <article class="ws-card">
          <strong>${esc(d.food_name)}</strong>
          <span>${esc(d.quantity)} ${esc(d.unit)} · ${d.servings} servings</span>
          ${open.length ? `
            <select data-match-select="${esc(d.id)}" aria-label="Choose an NGO request">${requestOptions}</select>
            <button type="button" class="ws-btn" data-action="match" data-id="${esc(d.id)}">Match to request</button>`
          : '<small>No open NGO requests right now.</small>'}
        </article>`).join('')
      : '<p class="ws-empty">No donations waiting to be matched. <button type="button" class="ws-btn ws-ghost" onclick="openPledgeDonationModal()">Donate now</button></p>';

    const tracked = mine.filter((d) => d.status !== 'pending').slice(0, 8);
    const trackedCards = tracked.map((d) => `
      <article class="ws-card">
        <strong>${esc(d.food_name)}</strong>
        <span>${d.matched_ngo ? `To ${esc(d.matched_ngo)}` : ''}</span>
        <small class="ws-badge ws-${esc(d.status)}">${esc(label(d.status))}</small>
      </article>`).join('');

    return `
      <h4>Waiting to be matched</h4>
      <div class="ws-grid">${pendingCards}</div>
      ${tracked.length ? `<h4>Your matched donations</h4><div class="ws-grid">${trackedCards}</div>` : ''}`;
  }

  function renderNgo(uid) {
    const mine = data.requests.filter((r) => r.user_id === uid);
    const myIds = new Set(mine.map((r) => r.id));
    const incoming = data.donations.filter((d) => d.matched_request_id && myIds.has(d.matched_request_id));
    const lastName = mine[0]?.ngo_name || '';

    const form = `
      <form class="ws-form" data-form="new-request">
        <h4>Post a food request</h4>
        <input name="ngo_name" placeholder="Organization name" value="${esc(lastName)}" required maxlength="120">
        <select name="category">${options(CATEGORIES, 'Cooked Meals')}</select>
        <input name="people_count" type="number" min="1" placeholder="People to feed" required>
        <input name="required_by" placeholder="Required by (e.g. 8:00 PM today)" required maxlength="80">
        <select name="urgency">${options(URGENCIES, 'Normal')}</select>
        <textarea name="notes" rows="2" placeholder="Notes (optional)" maxlength="500"></textarea>
        <button type="submit" class="ws-btn">Post request</button>
      </form>`;

    const cards = mine.length ? mine.map((r) => {
      if (r.id === editingRequestId) {
        return `
          <form class="ws-card ws-form" data-form="edit-request" data-id="${esc(r.id)}">
            <strong>Edit request · ${esc(r.ngo_name)}</strong>
            <select name="category">${options(CATEGORIES, r.category)}</select>
            <input name="people_count" type="number" min="1" value="${r.people_count}" required>
            <input name="required_by" value="${esc(r.required_by)}" required maxlength="80">
            <select name="urgency">${options(URGENCIES, r.urgency)}</select>
            <textarea name="notes" rows="2" maxlength="500">${esc(r.notes || '')}</textarea>
            <div class="ws-row">
              <button type="submit" class="ws-btn">Save</button>
              <button type="button" class="ws-btn ws-ghost" data-action="cancel-edit">Cancel</button>
            </div>
          </form>`;
      }
      return `
        <article class="ws-card">
          <strong>${esc(r.category)}</strong>
          <span>${r.people_count} people · ${esc(r.required_by)} · ${esc(r.urgency)} urgency</span>
          ${r.notes ? `<span class="ws-note">${esc(r.notes)}</span>` : ''}
          <small class="ws-badge ws-${esc(r.status)}">${esc(label(r.status))}</small>
          ${r.status !== 'fulfilled' ? `
            <div class="ws-row">
              ${r.status === 'open' ? `<button type="button" class="ws-btn ws-ghost" data-action="edit" data-id="${esc(r.id)}">Edit</button>` : ''}
              <button type="button" class="ws-btn" data-action="fulfil" data-id="${esc(r.id)}">Mark fulfilled</button>
            </div>` : ''}
        </article>`;
    }).join('') : '<p class="ws-empty">No requests yet.</p>';

    const incomingCards = incoming.length ? incoming.map((d) => `
      <article class="ws-card">
        <strong>${esc(d.food_name)}</strong>
        <span>${esc(d.quantity)} ${esc(d.unit)} · ${d.servings} servings</span>
        <small class="ws-badge ws-${esc(d.status)}">${esc(label(d.status))}</small>
      </article>`).join('') : '<p class="ws-empty">No donations matched to your requests yet.</p>';

    return `
      ${form}
      <h4>Your requests</h4><div class="ws-grid">${cards}</div>
      <h4>Incoming donations</h4><div class="ws-grid">${incomingCards}</div>`;
  }

  function renderRider(uid) {
    const available = data.jobs.filter((j) => j.status === 'available' && !j.assigned_rider_id);
    const mine = data.jobs.filter((j) => j.assigned_rider_id === uid && j.status !== 'delivered');
    const done = data.jobs.filter((j) => j.assigned_rider_id === uid && j.status === 'delivered').length;

    const jobInfo = (j) => `
      <strong>${esc(j.food_quantity)} → ${esc(j.ngo_name)}</strong>
      <span>Pickup ${esc(j.pickup_distance)} · Drop ${esc(j.drop_distance)} · ${esc(j.est_time)}</span>
      ${j.is_urgent ? '<small class="ws-badge ws-urgent">Urgent</small>' : ''}`;

    const mineCards = mine.length ? mine.map((j) => {
      const next = NEXT_STEP[j.status];
      return `
        <article class="ws-card">
          ${jobInfo(j)}
          <small class="ws-badge ws-${esc(j.status)}">${esc(label(j.status))}</small>
          ${next ? `<button type="button" class="ws-btn" data-action="advance" data-id="${esc(j.id)}" data-next="${esc(next.status)}">${esc(next.label)}</button>` : ''}
        </article>`;
    }).join('') : '<p class="ws-empty">No active deliveries.</p>';

    const availableCards = available.length ? available.map((j) => `
      <article class="ws-card">
        ${jobInfo(j)}
        <button type="button" class="ws-btn" data-action="accept" data-id="${esc(j.id)}">Accept job</button>
      </article>`).join('') : '<p class="ws-empty">No jobs available right now.</p>';

    return `
      <p class="ws-stat">Completed deliveries: <strong>${done}</strong></p>
      <h4>Your active deliveries</h4><div class="ws-grid">${mineCards}</div>
      <h4>Available jobs</h4><div class="ws-grid">${availableCards}</div>`;
  }

  // ───────────────────────── Actions ─────────────────────────
  async function run(task, successText) {
    if (busy) return;
    busy = true;
    host()?.classList.add('ws-busy');
    setMessage('Saving…');
    try {
      await task();
      setMessage(successText);
      await load();
      await live().refreshSharedFeed?.();
    } catch (error) {
      console.error('FoodBridge workspace action failed:', error);
      setMessage(error?.message || 'That change was not allowed. Refresh and try again.', true);
    } finally {
      busy = false;
      host()?.classList.remove('ws-busy');
    }
  }

  // An update that matches no row is how the database rules reject a change.
  function requireRow(result, message) {
    if (result.error) throw result.error;
    if (!result.data) throw new Error(message);
  }

  function readRequestForm(form) {
    const f = new FormData(form);
    const people = Number.parseInt(f.get('people_count'), 10);
    if (!Number.isInteger(people) || people <= 0) throw new Error('People to feed must be more than 0.');
    const requiredBy = String(f.get('required_by') || '').trim();
    if (!requiredBy) throw new Error('Enter when you need the food.');
    const notes = String(f.get('notes') || '').trim();
    return {
      category: String(f.get('category')),
      people_count: people,
      required_by: requiredBy,
      urgency: String(f.get('urgency')),
      notes: notes || null
    };
  }

  function onClick(event) {
    const button = event.target.closest('[data-action]');
    if (!button || !host()?.contains(button)) return;
    const { client, user } = live();
    const id = button.dataset.id;

    switch (button.dataset.action) {
      case 'recheck':
        return run(async () => {
          const res = await client.from('profiles').select('verified').eq('id', user.id).maybeSingle();
          if (res.error) throw res.error;
          window.foodBridgeLive.verified = Boolean(res.data?.verified);
          if (!window.foodBridgeLive.verified) throw new Error('Still waiting for approval.');
        }, 'Your account is verified. Welcome aboard!');
      case 'approve':
      case 'revoke': {
        const approve = button.dataset.action === 'approve';
        const name = button.dataset.name || 'this account';
        if (!approve && !window.confirm(`Revoke approval for ${name}? They will not be able to act until approved again.`)) return;
        return run(async () => {
          const { error } = await client.rpc('admin_set_verified', { p_user_id: button.dataset.user, p_verified: approve });
          if (error) throw error;
        }, approve ? `${name} is approved.` : `Approval revoked for ${name}.`);
      }
      case 'match': {
        const select = host().querySelector(`select[data-match-select="${CSS.escape(id)}"]`);
        const donation = data.donations.find((d) => d.id === id);
        if (!select?.value || !donation) return;
        return run(async () => {
          const { data: jobId, error } = await client.rpc('match_donation_request_and_create_job', {
            p_donation_id: id,
            p_request_id: select.value,
            p_food_quantity: `${donation.quantity} ${donation.unit}`,
            p_is_urgent: Boolean(donation.is_urgent)
          });
          if (error) throw error;
          if (!jobId) throw new Error('The donation could not be matched.');
        }, 'Donation matched. A rider job was created.');
      }
      case 'edit':
        editingRequestId = id;
        host().innerHTML = '';
        return render();
      case 'cancel-edit':
        editingRequestId = null;
        host().innerHTML = '';
        return render();
      case 'fulfil':
        if (!window.confirm('Mark this request as fulfilled? Donors will no longer see it. This cannot be undone.')) return;
        return run(async () => {
          const res = await client.from('ngo_requests').update({ status: 'fulfilled' }).eq('id', id).select('id').maybeSingle();
          requireRow(res, 'Could not update the request.');
        }, 'Request marked as fulfilled.');
      case 'accept':
        return run(async () => {
          const res = await client.from('rider_jobs')
            .update({ status: 'accepted', assigned_rider_id: user.id })
            .eq('id', id).eq('status', 'available')
            .select('id').maybeSingle();
          requireRow(res, 'This job was just taken by another rider.');
        }, 'Job accepted. It is now in your active deliveries.');
      case 'advance': {
        const next = button.dataset.next;
        if (next === 'delivered' && !window.confirm('Confirm the NGO received the food?')) return;
        return run(async () => {
          const res = await client.from('rider_jobs').update({ status: next }).eq('id', id).select('id').maybeSingle();
          requireRow(res, 'Could not update the delivery.');
        }, next === 'delivered' ? 'Delivered. Thank you!' : `Delivery updated: ${label(next)}.`);
      }
    }
  }

  function onSubmit(event) {
    const form = event.target.closest('form[data-form]');
    if (!form || !host()?.contains(form)) return;
    event.preventDefault();
    const { client, user } = live();

    if (form.dataset.form === 'new-request') {
      let row;
      try {
        const name = String(new FormData(form).get('ngo_name') || '').trim();
        if (!name) throw new Error('Enter your organization name.');
        row = { id: uuid('r'), user_id: user.id, ngo_name: name, status: 'open', distance: 1.5, ...readRequestForm(form) };
      } catch (error) {
        return setMessage(error.message, true);
      }
      return run(async () => {
        const { error } = await client.from('ngo_requests').insert(row);
        if (error) throw error;
      }, `Request for ${row.people_count} people posted.`);
    }

    if (form.dataset.form === 'edit-request') {
      let changes;
      try {
        changes = readRequestForm(form);
      } catch (error) {
        return setMessage(error.message, true);
      }
      const id = form.dataset.id;
      return run(async () => {
        const res = await client.from('ngo_requests').update(changes).eq('id', id).select('id').maybeSingle();
        requireRow(res, 'Could not update the request. It may already be matched.');
        editingRequestId = null;
      }, 'Request updated.');
    }
  }

  window.foodBridgeWorkspace = {
    refresh: load,
    clear() {
      data = { donations: [], requests: [], jobs: [] };
      editingRequestId = null;
      adminAccounts = null;
      setMessage('');
      render();
    }
  };

  window.addEventListener('DOMContentLoaded', () => {
    const el = host();
    if (!el) return;
    el.addEventListener('click', onClick);
    el.addEventListener('submit', onSubmit);
    render();
  });
  // live-data.js fires this after every Realtime change, the 5-second check, and sign-in.
  window.addEventListener('foodbridge:feed-updated', () => { void load(); });
})();

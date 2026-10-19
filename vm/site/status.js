const labels = { up: "Running", down: "Not responding", pending: "Coming soon" };

async function refresh() {
  try {
    const response = await fetch("/status.json", { cache: "no-store" });
    if (!response.ok) throw new Error(response.status);
    const { checked, services } = await response.json();
    for (const { id, status, url, commit } of services) {
      const row = document.getElementById(id);
      const state = row.querySelector(".state");
      state.textContent = labels[status];
      state.className = `state ${status}`;
      state.title = commit ? `Version ${commit}` : "";
      const link = row.querySelector(".open");
      link.href = url;
      link.hidden = status !== "up";
    }
    document.getElementById("checked").textContent = `Last checked ${new Date(checked).toLocaleString()}.`;
  } catch {
    document.getElementById("checked").textContent = "The status check is not available yet.";
  }
}
refresh();
setInterval(refresh, 60000);

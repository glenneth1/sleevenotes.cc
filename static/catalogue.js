const filter = document.querySelector("#filter");
if (filter) {
  const input = filter.querySelector("input");
  const rows = [...document.querySelectorAll(".tracks li")];
  function update() {
    const query = input.value.toLowerCase().trim();
    let count = 0;
    for (const row of rows) {
      const titles = row.querySelectorAll(".track-title strong, .track-title em");
      const text = Array.from(titles, title => title.textContent).join(" ");
      row.hidden = !text.toLowerCase().includes(query);
      if (!row.hidden) count++;
    }
    document.querySelector("#count").textContent = count
      ? `${count} review${count === 1 ? "" : "s"}, newest first`
      : "No matching reviews. Try another artist or album.";
  }
  filter.hidden = false;
  input.addEventListener("input", update);
  window.addEventListener("pageshow", update);
}

const pageJump = document.querySelector(".page-jump");

if (pageJump) {
  const scroller = document.scrollingElement;
  const header = document.querySelector(".site-header");
  const [up, down] = pageJump.querySelectorAll("a");
  const updateVisibility = () => {
    const focused = document.activeElement;
    const remaining = scroller.scrollHeight - scroller.clientHeight;
    pageJump.hidden = remaining <= 1;
    up.hidden = scroller.scrollTop <= 1;
    down.hidden = scroller.scrollTop >= remaining - 1;
    if (pageJump.hidden) return;
    if (focused === up && up.hidden) down.focus({ preventScroll: true });
    if (focused === down && down.hidden) up.focus({ preventScroll: true });
  };
  const layout = () => {
    document.documentElement.style.setProperty("--bar-height", header.offsetHeight + "px");
    updateVisibility();
  };
  const observer = new ResizeObserver(layout);
  observer.observe(header);
  observer.observe(document.documentElement);
  observer.observe(document.body);
  window.addEventListener("resize", updateVisibility);
  window.addEventListener("scroll", updateVisibility, { passive:true });
  pageJump.addEventListener("click", (event) => {
    const target = event.target.closest("a");
    if (!target || event.button !== 0 || event.metaKey || event.ctrlKey || event.shiftKey || event.altKey) return;
    event.preventDefault();
    window.scrollTo({
      top: target.hash === "#page-top" ? 0 : scroller.scrollHeight,
      behavior: "instant",
    });
    updateVisibility();
  });
  layout();
}

const menu = document.querySelector(".menu");
if (menu) {
  const nav = document.getElementById(menu.getAttribute("aria-controls"));
  const close = () => {
    menu.setAttribute("aria-expanded", "false");
    nav.classList.remove("open");
  };
  menu.hidden = false;
  menu.onclick = () => menu.setAttribute("aria-expanded", String(nav.classList.toggle("open")));
  document.addEventListener("click", event => {
    if (!menu.contains(event.target)) close();
  });
  document.addEventListener("keydown", event => {
    if (event.key !== "Escape" || !nav.classList.contains("open")) return;
    close();
    menu.focus();
  });
  document.addEventListener("focusin", event => {
    if (!menu.contains(event.target) && !nav.contains(event.target)) close();
  });
  if (location.protocol === "file:") {
    document.querySelectorAll('a[href="/"],a[href="/admin/"]').forEach(link => {
      link.addEventListener("click", event => {
        event.preventDefault();
        document.querySelector("#local-info").showModal();
      });
    });
  }
}

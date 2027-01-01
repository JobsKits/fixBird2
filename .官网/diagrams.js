(() => {
  const assets = window.RepairWorkbenchDiagrams;
  const viewport = window.JobsDiagramViewport;

  function mount(frame, diagram, options) {
    frame.innerHTML = assets[diagram];
    return viewport.mount(frame, options);
  }

  const architecture = document.querySelector('[data-diagram="architecture"]');
  if (architecture) mount(architecture, "architecture");

  const selector = document.querySelector("#diagram-platform");
  if (!selector) return;

  const frame = document.querySelector("#deployment-diagram");
  const platforms = new Set(Array.from(selector.options, option => option.value));
  let dispose;

  function render() {
    const requested = window.location.hash.slice(1);
    selector.value = platforms.has(requested) ? requested : "macos";
    dispose?.();
    frame.setAttribute("aria-label", selector.selectedOptions[0].textContent + " 部署流程图");
    dispose = mount(frame, selector.value, { initialZoom: 2.35 });
  }

  selector.addEventListener("change", () => {
    window.location.hash = selector.value;
  });
  window.addEventListener("hashchange", render);
  render();
})();

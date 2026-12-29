export function addMapPanControl(L, map, labels, position) {
	const directions = [
		["up", 0, -100],
		["left", -100, 0],
		["right", 100, 0],
		["down", 0, 100],
	];

	const control = L.control({ position });
	control.onAdd = () => {
		const container = L.DomUtil.create("div", "leaflet-control-pan");

		for (const [direction, x, y] of directions) {
			const button = L.DomUtil.create(
				"button",
				`leaflet-bar leaflet-control-pan-button leaflet-control-pan-button-${direction}`,
				container,
			);
			button.type = "button";
			button.setAttribute("aria-label", labels[direction]);
			button.title = labels[direction];
			button.textContent = "⌃";

			L.DomEvent.disableClickPropagation(button);
			L.DomEvent.on(button, "click", (event) => {
				L.DomEvent.preventDefault(event);
				map.panBy([x, y]);
			});
		}

		return container;
	};

	control.addTo(map);
}

import { Controller } from "@hotwired/stimulus";

export default class extends Controller {
	static values = { markers: Array, styleUrl: String, labels: Object };

	async connect() {
		const { whenVisible } = await import("controllers/mixins/when_visible");
		if (!this.element.isConnected) return;
		this._stopWatching = whenVisible(this.element, () => this._loadMap());
	}

	disconnect() {
		this._stopWatching?.();
		this.map?.remove();
	}

	async _loadMap() {
		const [leafletMod] = await Promise.all([
			import("leaflet"),
			import("@maplibre/maplibre-gl-leaflet"),
			import("controllers/mixins/map_css").then((m) => m.ensureMaplibreCss()),
		]);
		window.L = leafletMod.default || leafletMod;

		this.markerCluster = await import("leaflet.markercluster");

		if (!this.element.isConnected) return;

		this.createMap();
	}

	createMap() {
		this.map = L.map(this.element, {
			scrollWheelZoom: false,
			zoomControl: false,
			maxZoom: 18,
			zoomSnap: 0.1,
		});
		this.map.attributionControl.setPrefix(false);

		L.control
			.zoom({
				position: "topright",
				zoomInTitle: this.labelsValue.zoomIn,
				zoomOutTitle: this.labelsValue.zoomOut,
			})
			.addTo(this.map);
		const plural = new Intl.PluralRules(document.documentElement.lang);

		L.maplibreGL({
			style: this.styleUrlValue,
			attribution:
				'&copy; <a href="https://openstreetmap.org/copyright">OpenStreetMap</a> contributors',
		})
			// MapLibre names its canvas "Map" too; the map's own container is the one landmark.
			.on("add", (e) =>
				e.target.getContainer().setAttribute("aria-hidden", "true"),
			)
			.addTo(this.map);

		const { MarkerClusterGroup } = this.markerCluster;
		const cluster = new MarkerClusterGroup({
			showCoverageOnHover: false,
			// Wide enough that a cluster icon (up to 52px) never overlaps a neighbouring marker
			maxClusterRadius: 60,
			spiderfyOnMaxZoom: true,
			iconCreateFunction: (c) => {
				const count = c.getChildCount();
				const size = count > 50 ? "lg" : count > 10 ? "md" : "sm";
				const dims = { sm: 36, md: 44, lg: 52 }[size];
				const label = (
					plural.select(count) === "one"
						? this.labelsValue.clusterOne
						: this.labelsValue.clusterOther
				).replace("%{count}", count);
				return L.divIcon({
					html: `<span aria-hidden="true">${count}</span><span class="sr-only">${label}</span>`,
					className: `cluster-marker cluster-${size}`,
					iconSize: L.point(dims, dims),
				});
			},
		});

		// A 24px target around the 10px dot, the smallest tap target WCAG allows
		const icon = L.divIcon({
			className: "partner-dot-target",
			html: '<span class="partner-dot"></span>',
			iconSize: [24, 24],
			iconAnchor: [12, 12],
		});

		for (const m of this.markersValue) {
			if (!m.lat || !m.lon) continue;
			const marker = L.marker([m.lat, m.lon], {
				icon,
				title: m.name ?? "",
				keyboard: !!m.name,
			});
			if (m.name) {
				marker.bindPopup(this.popupContent(m), { closeButton: false });
			}
			cluster.addLayer(marker);
		}

		this.map.addLayer(cluster);

		if (this.markersValue.length > 0) {
			const bounds = cluster.getBounds();
			if (bounds.isValid()) {
				// The extra bottom padding keeps markers off the map credit
				this.map.fitBounds(bounds, {
					paddingTopLeft: [10, 10],
					paddingBottomRight: [10, 40],
				});
			}
		} else {
			this.map.setView([54.0, -2.0], 6);
		}

		this.map.invalidateSize(true);
	}

	// An element, because Leaflet reads a string as HTML
	popupContent({ name, url }) {
		const content = document.createElement(url ? "a" : "span");
		if (url) content.href = url;
		content.textContent = name;
		return content;
	}
}

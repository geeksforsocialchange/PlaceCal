export function clusterOptions(labels, keyboard = true) {
	const plural = new Intl.PluralRules(document.documentElement.lang);
	const labelFor = (count) =>
		(plural.select(count) === "one"
			? labels.clusterOne
			: labels.clusterOther
		).replace("%{count}", count);

	return {
		showCoverageOnHover: false,
		// Wide enough that a cluster icon (up to 52px) never overlaps a neighbouring marker
		maxClusterRadius: 60,
		spiderfyOnMaxZoom: true,
		clusterLabel: (cluster) => labelFor(cluster.getChildCount()),
		iconCreateFunction: (cluster) => {
			cluster.options.keyboard = keyboard;
			const count = cluster.getChildCount();
			const size = count > 50 ? "lg" : count > 10 ? "md" : "sm";
			const dims = { sm: 36, md: 44, lg: 52 }[size];
			return L.divIcon({
				html: `<span aria-hidden="true">${count}</span><span class="sr-only">${labelFor(count)}</span>`,
				className: `cluster-marker cluster-${size}`,
				iconSize: L.point(dims, dims),
			});
		},
	};
}

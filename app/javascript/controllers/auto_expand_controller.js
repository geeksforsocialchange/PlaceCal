import { Controller } from "@hotwired/stimulus";

// Auto-expand textarea to fit content
export default class extends Controller {
	connect() {
		this.resize = this.resize.bind(this);
		this.resize();
		this.element.addEventListener("input", this.resize);

		// A new width wraps the text differently, so the height has to follow
		this.widthObserver = new ResizeObserver(() => {
			if (this.element.offsetWidth !== this.fittedWidth) this.resize();
		});
		this.widthObserver.observe(this.element);
	}

	disconnect() {
		this.element.removeEventListener("input", this.resize);
		this.widthObserver.disconnect();
	}

	resize() {
		this.element.style.height = "auto";
		// scrollHeight leaves out the borders, which box-sizing counts in height
		const borders = this.element.offsetHeight - this.element.clientHeight;
		this.element.style.height = `${this.element.scrollHeight + borders}px`;
		this.fittedWidth = this.element.offsetWidth;
	}
}

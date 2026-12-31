import sys
import numpy as np
import pyqtgraph as pg

from PyQt6.QtWidgets import (
    QApplication,
    QWidget,
    QVBoxLayout,
    QHBoxLayout,
    QPushButton,
    QLabel,
    QGroupBox,
    QSplitter,
    QCheckBox,
)

from PyQt6.QtCore import Qt


# Codec sample rate: 12.5 MHz master clock / 256
SAMPLE_RATE = 48828.125  # Hz


class Oscilloscope(QWidget):

    def __init__(self):
        super().__init__()

        self.setWindowTitle("FPGA Audio Oscilloscope")
        self.resize(1400, 900)

        # Store waveform samples
        self.samples = np.array([])

        # Create plot widgets
        self.plot = pg.PlotWidget()
        self.fft_plot = pg.PlotWidget()

        # --------------------------------------------------------
        # Cursor graphics items (waveform)
        # --------------------------------------------------------
        self.cursor_v1 = pg.InfiniteLine(
            angle=90,
            movable=True,
            pen=pg.mkPen('#ffff00', width=2)
        )  # Vertical cursor 1

        self.cursor_v2 = pg.InfiniteLine(
            angle=90,
            movable=True,
            pen=pg.mkPen('#00ffff', width=2)
        )  # Vertical cursor 2

        self.cursor_h1 = pg.InfiniteLine(
            angle=0,
            movable=True,
            pen=pg.mkPen('#ff00ff', width=2)
        )  # Horizontal cursor 1

        self.cursor_h2 = pg.InfiniteLine(
            angle=0,
            movable=True,
            pen=pg.mkPen('#00ff00', width=2)
        )  # Horizontal cursor 2

        # Initial cursor positions (visible)
        self.cursor_v1.setValue(510)
        self.cursor_v2.setValue(600)
        self.cursor_h1.setValue(2048)
        self.cursor_h2.setValue(2100)

        # Drag lock state variables
        self.lock_vertical_drag = False
        self.lock_horizontal_drag = False

        # Build GUI
        self.setup_plot()
        self.build_gui()

        # Connect cursor movement to measurement updates
        self.cursor_v1.sigPositionChanged.connect(self.update_cursor_measurements)
        self.cursor_v2.sigPositionChanged.connect(self.update_cursor_measurements)
        self.cursor_h1.sigPositionChanged.connect(self.update_cursor_measurements)
        self.cursor_h2.sigPositionChanged.connect(self.update_cursor_measurements)

        # Load first waveform
        self.update_plot()


    # ------------------------------------------------------------
    # Configure plot appearance
    # ------------------------------------------------------------
    def setup_plot(self):

        self.plot.setTitle("Captured Waveform")
        self.plot.setLabel("left", "Amplitude (ADC Counts)")
        self.plot.setLabel("bottom", "Sample Index")

        # Display oscilloscope-style grid
        self.plot.showGrid(x=True, y=True)

        # Add cursors to waveform plot
        self.plot.addItem(self.cursor_v1)
        self.plot.addItem(self.cursor_v2)
        self.plot.addItem(self.cursor_h1)
        self.plot.addItem(self.cursor_h2)

        # Override mouse drag behaviour for drag locks
        self.plot.getViewBox().mouseDragEvent = self.custom_mouse_drag_event

        # FFT plot
        self.fft_plot.setTitle("Frequency Spectrum")
        self.fft_plot.setLabel("left", "Magnitude (ADC Counts)")
        self.fft_plot.setLabel("bottom", "Frequency (Hz)")
        self.fft_plot.showGrid(x=True, y=True)


    # ------------------------------------------------------------
    # Build GUI layout
    # ------------------------------------------------------------
    def build_gui(self):

        main_layout = QVBoxLayout()

        # ========================================================
        # Toolbar
        # ========================================================

        toolbar = QHBoxLayout()

        self.capture_button = QPushButton("Capture")
        self.capture_button.clicked.connect(self.update_plot)

        self.auto_button = QPushButton("Auto Scale")
        self.auto_button.clicked.connect(self.auto_scale)

        # Cursor visibility checkbox
        self.cursor_checkbox = QCheckBox("Show Cursors")
        self.cursor_checkbox.setChecked(True)
        self.cursor_checkbox.stateChanged.connect(self.toggle_cursors)

        # Zoom buttons
        self.hminus_button = QPushButton("H -")
        self.hplus_button = QPushButton("H +")
        self.vminus_button = QPushButton("V -")
        self.vplus_button = QPushButton("V +")

        self.hminus_button.clicked.connect(self.zoom_out_horizontal)
        self.hplus_button.clicked.connect(self.zoom_in_horizontal)
        self.vminus_button.clicked.connect(self.zoom_out_vertical)
        self.vplus_button.clicked.connect(self.zoom_in_vertical)

        # Re-center waveform button
        self.recenter_button = QPushButton("Re-Center")
        self.recenter_button.clicked.connect(self.recenter_waveform)

        # Go to Start / Go to End buttons
        self.goto_start_button = QPushButton("Go to Start")
        self.goto_end_button = QPushButton("Go to End")

        self.goto_start_button.clicked.connect(self.goto_start)
        self.goto_end_button.clicked.connect(self.goto_end)

        # Drag lock checkboxes
        self.vertical_lock_checkbox = QCheckBox("Lock Vertical Drag")
        self.horizontal_lock_checkbox = QCheckBox("Lock Horizontal Drag")

        self.vertical_lock_checkbox.stateChanged.connect(self.update_drag_locks)
        self.horizontal_lock_checkbox.stateChanged.connect(self.update_drag_locks)

        # FFT controls
        self.fft_auto_button = QPushButton("FFT Auto Scale")
        self.fft_auto_button.clicked.connect(self.fft_auto_scale)

        # Toolbar layout
        toolbar.addWidget(self.capture_button)
        toolbar.addWidget(self.auto_button)
        toolbar.addWidget(self.cursor_checkbox)
        toolbar.addWidget(self.recenter_button)
        toolbar.addWidget(self.goto_start_button)
        toolbar.addWidget(self.goto_end_button)
        toolbar.addWidget(self.vertical_lock_checkbox)
        toolbar.addWidget(self.horizontal_lock_checkbox)
        toolbar.addStretch()

        toolbar.addWidget(self.hminus_button)
        toolbar.addWidget(self.hplus_button)
        toolbar.addWidget(self.vminus_button)
        toolbar.addWidget(self.vplus_button)
        toolbar.addStretch()

        toolbar.addWidget(self.fft_auto_button)
        toolbar.addStretch()

        main_layout.addLayout(toolbar)

        # ========================================================
        # Measurements panel
        # ========================================================

        measurements = QGroupBox("Measurements")

        measurement_layout = QVBoxLayout()

        # Measurement labels
        self.vpp_label = QLabel("Vpp: --")
        self.mean_label = QLabel("Mean: --")
        self.offset_label = QLabel("DC Offset: --")
        self.rms_label = QLabel("RMS (AC): --")
        self.freq_label = QLabel("Frequency: --")

        measurement_layout.addWidget(self.vpp_label)
        measurement_layout.addWidget(self.mean_label)
        measurement_layout.addWidget(self.offset_label)
        measurement_layout.addWidget(self.rms_label)
        measurement_layout.addWidget(self.freq_label)

        # Cursor measurement labels
        self.dx_label = QLabel("ΔX: -- samples")
        self.dt_label = QLabel("Δt: -- s")
        self.dy_label = QLabel("ΔY: -- counts")
        self.dv_label = QLabel("ΔV: -- counts")

        measurement_layout.addWidget(self.dx_label)
        measurement_layout.addWidget(self.dt_label)
        measurement_layout.addWidget(self.dy_label)
        measurement_layout.addWidget(self.dv_label)

        measurements.setLayout(measurement_layout)

        # ========================================================
        # FFT panel
        # ========================================================

        fft_group = QGroupBox("FFT")

        fft_layout = QVBoxLayout()

        # FFT plot
        fft_layout.addWidget(self.fft_plot)

        # Dominant frequency label
        self.fft_peak_label = QLabel(
            "Dominant Frequency: --"
        )

        fft_layout.addWidget(self.fft_peak_label)

        fft_group.setLayout(fft_layout)

        # --------------------------------------------------------
        # Waveform / FFT splitter
        # --------------------------------------------------------

        plot_splitter = QSplitter(Qt.Orientation.Vertical)
        plot_splitter.addWidget(self.plot)
        plot_splitter.addWidget(fft_group)

        plot_splitter.setStretchFactor(0, 3)
        plot_splitter.setStretchFactor(1, 1)

        # --------------------------------------------------------
        # Main splitter
        # --------------------------------------------------------

        main_splitter = QSplitter(Qt.Orientation.Horizontal)
        main_splitter.addWidget(plot_splitter)
        main_splitter.addWidget(measurements)

        main_splitter.setStretchFactor(0, 4)
        main_splitter.setStretchFactor(1, 1)

        main_layout.addWidget(main_splitter)

        self.setLayout(main_layout)


    # ------------------------------------------------------------
    # Load captured samples from file
    # ------------------------------------------------------------
    def load_samples(self):

        self.samples = np.loadtxt(
            "samples.txt",
            dtype=int
        )


    # ------------------------------------------------------------
    # Update waveform plot
    # ------------------------------------------------------------
    def update_plot(self):

        # Read newest capture
        self.load_samples()

        # Sample index
        t = np.arange(len(self.samples))

        # Plot waveform
        self.plot.plot(
            t,
            self.samples,
            clear=True
        )

        # clear=True also removes the cursors, so add them back.
        # Hidden cursors stay hidden (see toggle_cursors).
        self.plot.addItem(self.cursor_v1)
        self.plot.addItem(self.cursor_v2)
        self.plot.addItem(self.cursor_h1)
        self.plot.addItem(self.cursor_h2)

        # Automatically fit waveform after loading
        self.auto_scale()

        # Update measurement panel
        self.update_measurements()

        # Update FFT display
        self.update_fft()

        # Automatically fit FFT after loading
        self.fft_auto_scale()

        # Update cursor-derived measurements after new data
        if self.cursor_checkbox.isChecked():
            self.update_cursor_measurements()


    # ------------------------------------------------------------
    # Automatically scale plot
    # ------------------------------------------------------------
    def auto_scale(self):

        if len(self.samples) == 0:
            return

        # Horizontal axis
        self.plot.setXRange(
            0,
            len(self.samples) - 1,
            padding=0
        )

        # Vertical axis
        ymin = np.min(self.samples)
        ymax = np.max(self.samples)

        padding = max(
            10,
            int((ymax - ymin) * 0.05)
        )

        self.plot.setYRange(
            ymin - padding,
            ymax + padding
        )


    # ------------------------------------------------------------
    # Waveform Zoom Functions (H+/H–, V+/V–)
    # ------------------------------------------------------------

    def zoom_in_horizontal(self):
        x_min, x_max = self.plot.viewRange()[0]
        span = (x_max - x_min) * 0.8    # zoom in 20%
        center = (x_min + x_max) / 2
        self.plot.setXRange(center - span/2, center + span/2)

    def zoom_out_horizontal(self):
        x_min, x_max = self.plot.viewRange()[0]
        span = (x_max - x_min) * 1.25   # zoom out 25%
        center = (x_min + x_max) / 2
        self.plot.setXRange(center - span/2, center + span/2)

    def zoom_in_vertical(self):
        y_min, y_max = self.plot.viewRange()[1]
        span = (y_max - y_min) * 0.8    # zoom in 20%
        center = (y_min + y_max) / 2
        self.plot.setYRange(center - span/2, center + span/2)

    def zoom_out_vertical(self):
        y_min, y_max = self.plot.viewRange()[1]
        span = (y_max - y_min) * 1.25   # zoom out 25%
        center = (y_min + y_max) / 2
        self.plot.setYRange(center - span/2, center + span/2)


    # ------------------------------------------------------------
    # Re-center waveform (keep zoom)
    # ------------------------------------------------------------
    def recenter_waveform(self):
        if len(self.samples) == 0:
            return

        # Current ranges
        x_min, x_max = self.plot.viewRange()[0]
        y_min, y_max = self.plot.viewRange()[1]

        # Compute waveform center
        center_x = len(self.samples) / 2
        center_y = np.mean(self.samples)

        # Keep same spans
        span_x = x_max - x_min
        span_y = y_max - y_min

        # Re-center
        self.plot.setXRange(center_x - span_x/2, center_x + span_x/2)
        self.plot.setYRange(center_y - span_y/2, center_y + span_y/2)


    # ------------------------------------------------------------
    # Go to Start (sample index 0)
    # ------------------------------------------------------------
    def goto_start(self):
        if len(self.samples) == 0:
            return

        x_min, x_max = self.plot.viewRange()[0]
        span_x = x_max - x_min

        # Align left edge to sample 0
        self.plot.setXRange(0, span_x, padding=0)


    # ------------------------------------------------------------
    # Go to End (last sample)
    # ------------------------------------------------------------
    def goto_end(self):
        if len(self.samples) == 0:
            return

        x_min, x_max = self.plot.viewRange()[0]
        span_x = x_max - x_min

        # Align right edge to last sample
        end = len(self.samples) - 1
        self.plot.setXRange(end - span_x, end, padding=0)


    # ------------------------------------------------------------
    # Update drag lock states
    # ------------------------------------------------------------
    def update_drag_locks(self):
        self.lock_vertical_drag = self.vertical_lock_checkbox.isChecked()
        self.lock_horizontal_drag = self.horizontal_lock_checkbox.isChecked()


    # ------------------------------------------------------------
    # Custom mouse drag handler for drag locks
    # ------------------------------------------------------------
    def custom_mouse_drag_event(self, ev, axis=None):
        vb = self.plot.getViewBox()

        if ev.isStart():
            vb._drag_start_position = ev.pos()
            vb._drag_start_range = vb.viewRange()
            ev.accept()
            return

        if ev.isFinish():
            ev.accept()
            return

        # Movement delta
        delta = ev.pos() - vb._drag_start_position

        dx = delta.x()
        dy = delta.y()

        # Dragging on an axis (0 = x, 1 = y) only moves that axis
        if axis == 0:
            dy = 0
        elif axis == 1:
            dx = 0

        # Apply drag locks
        if self.lock_vertical_drag and not self.lock_horizontal_drag:
            dy = 0  # horizontal-only drag

        if self.lock_horizontal_drag and not self.lock_vertical_drag:
            dx = 0  # vertical-only drag

        if self.lock_horizontal_drag and self.lock_vertical_drag:
            return  # no dragging allowed

        # Convert pixel drag to axis movement
        x_range, y_range = vb._drag_start_range
        w = vb.width()
        h = vb.height()

        new_x_min = x_range[0] - dx * (x_range[1] - x_range[0]) / w
        new_x_max = x_range[1] - dx * (x_range[1] - x_range[0]) / w

        new_y_min = y_range[0] + dy * (y_range[1] - y_range[0]) / h
        new_y_max = y_range[1] + dy * (y_range[1] - y_range[0]) / h

        vb.setXRange(new_x_min, new_x_max, padding=0)
        vb.setYRange(new_y_min, new_y_max, padding=0)

        ev.accept()


    # ------------------------------------------------------------
    # Calculate waveform measurements
    # ------------------------------------------------------------
    def update_measurements(self):

        if len(self.samples) == 0:
            return

        samples = self.samples.astype(float)

        # Peak-to-peak
        vpp = np.max(samples) - np.min(samples)

        # Mean value
        mean = np.mean(samples)

        # DC offset (2048 corresponds approximately to 0 V)
        dc_offset = mean - 2048

        # AC RMS
        rms = np.sqrt(np.mean((samples - mean) ** 2))

        # --------------------------------------------------------
        # Frequency estimate using positive-going zero crossings
        # --------------------------------------------------------

        centered = samples - mean

        crossings = np.where(
            (centered[:-1] < 0) &
            (centered[1:] >= 0)
        )[0]

        frequency_text = "--"

        if len(crossings) >= 2:

            periods = np.diff(crossings)

            average_period = np.mean(periods)

            frequency = SAMPLE_RATE / average_period

            frequency_text = f"{frequency:.1f} Hz"

        # Update labels
        self.vpp_label.setText(f"Vpp: {vpp:.0f} counts")

        self.mean_label.setText(f"Mean: {mean:.1f}")

        self.offset_label.setText(
            f"DC Offset: {dc_offset:+.1f} counts"
        )

        self.rms_label.setText(
            f"RMS (AC): {rms:.1f} counts"
        )

        self.freq_label.setText(
            f"Frequency: {frequency_text}"
        )


    # ------------------------------------------------------------
    # Toggle cursor visibility
    # ------------------------------------------------------------
    def toggle_cursors(self):
        visible = self.cursor_checkbox.isChecked()

        # Show or hide all cursor lines
        self.cursor_v1.setVisible(visible)
        self.cursor_v2.setVisible(visible)
        self.cursor_h1.setVisible(visible)
        self.cursor_h2.setVisible(visible)

        # Update measurement labels only if visible
        if visible:
            self.update_cursor_measurements()
        else:
            self.dx_label.setText("ΔX: -- samples")
            self.dt_label.setText("Δt: -- s")
            self.dy_label.setText("ΔY: -- counts")
            self.dv_label.setText("ΔV: -- counts")


    # ------------------------------------------------------------
    # Cursor-based measurements (ΔX, ΔY, Δt, ΔV)
    # ------------------------------------------------------------
    def update_cursor_measurements(self):

        if len(self.samples) == 0:
            # No data yet
            self.dx_label.setText("ΔX: -- samples")
            self.dt_label.setText("Δt: -- s")
            self.dy_label.setText("ΔY: -- counts")
            self.dv_label.setText("ΔV: -- counts")
            return

        # Get cursor positions
        x1 = self.cursor_v1.value()
        x2 = self.cursor_v2.value()

        y1 = self.cursor_h1.value()
        y2 = self.cursor_h2.value()

        # ΔX in samples
        dx = x2 - x1

        # Δt in seconds
        dt = dx / SAMPLE_RATE

        # ΔY from horizontal cursors (counts)
        dy = y2 - y1

        # ΔV from waveform at vertical cursor positions (counts)
        samples = self.samples.astype(float)

        def sample_at_x(x):
            idx = int(round(x))
            if idx < 0 or idx >= len(samples):
                return None
            return samples[idx]

        v1 = sample_at_x(x1)
        v2 = sample_at_x(x2)

        if v1 is not None and v2 is not None:
            dv = v2 - v1
            dv_text = f"{dv:.1f} counts"
        else:
            dv_text = "-- counts"

        # Update labels
        self.dx_label.setText(f"ΔX: {dx:.1f} samples")
        self.dt_label.setText(f"Δt: {dt:.6f} s")
        self.dy_label.setText(f"ΔY: {dy:.1f} counts")
        self.dv_label.setText(f"ΔV: {dv_text}")


    # ------------------------------------------------------------
    # Compute and display FFT
    # ------------------------------------------------------------
    def update_fft(self):

        if len(self.samples) == 0:
            return

        samples = self.samples.astype(float)

        # Remove DC component
        samples = samples - np.mean(samples)

        # Compute FFT
        fft = np.fft.rfft(samples)

        # Normalize FFT magnitude
        #
        # Converts raw FFT values into approximately
        # the same units as waveform amplitude.
        #
        magnitude = (
            np.abs(fft)
            /
            (len(samples)/2)
        )

        frequencies = np.fft.rfftfreq(
            len(samples),
            d=1 / SAMPLE_RATE
        )

        # Plot spectrum
        self.fft_plot.plot(
            frequencies,
            magnitude,
            clear=True
        )

        # --------------------------------------------------------
        # Find dominant frequency (ignore DC)
        # --------------------------------------------------------

        if len(magnitude) > 1:

            peak_index = np.argmax(magnitude[1:]) + 1

            peak_frequency = frequencies[peak_index]

            self.fft_peak_label.setText(
                f"Dominant Frequency: {peak_frequency:.1f} Hz"
            )

        else:

            self.fft_peak_label.setText(
                "Dominant Frequency: --"
            )

    # ------------------------------------------------------------
    # FFT auto scale
    # ------------------------------------------------------------
    def fft_auto_scale(self):

        # Keep frequency axis fixed from 0 Hz to Nyquist
        self.fft_plot.setXRange(
            0,
            SAMPLE_RATE / 2,
            padding=0
        )

        # Automatically fit magnitude axis
        self.fft_plot.enableAutoRange(axis='y')


def main():
    app = QApplication(sys.argv)

    window = Oscilloscope()
    window.show()

    sys.exit(app.exec())


if __name__ == "__main__":
    main()

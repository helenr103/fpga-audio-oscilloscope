import sys
import numpy as np
import pyqtgraph as pg
from PyQt6.QtWidgets import QApplication, QWidget, QVBoxLayout


class Oscilloscope(QWidget):

    def __init__(self):
        super().__init__()

        self.setWindowTitle("FPGA Audio Oscilloscope")

        self.plot = pg.PlotWidget()
        self.plot.setLabel('left', 'Amplitude')
        self.plot.setLabel('bottom', 'Sample')

        layout = QVBoxLayout()
        layout.addWidget(self.plot)

        self.setLayout(layout)

        self.update_plot()


    def update_plot(self):

        # Load FPGA samples
        samples = np.loadtxt(
            "samples.txt",
            dtype=int
        )

        # Sample index
        t = np.arange(len(samples))

        # Plot real waveform
        self.plot.plot(
            t,
            samples,
            clear=True
        )



app = QApplication(sys.argv)

window = Oscilloscope()
window.show()

sys.exit(app.exec())
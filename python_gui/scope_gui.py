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

        samples = 1024

        t = np.arange(samples)

        # fake 1 kHz sine wave
        waveform = 2048 + 500*np.sin(2*np.pi*t/50)

        self.plot.plot(
            t,
            waveform,
            clear=True
        )



app = QApplication(sys.argv)

window = Oscilloscope()
window.show()

sys.exit(app.exec())
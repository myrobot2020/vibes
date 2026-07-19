
from kivy.app import App
from kivy.uix.boxlayout import BoxLayout
from kivy.uix.gridlayout import GridLayout
from kivy.uix.scrollview import ScrollView
from kivy.uix.label import Label
from kivy.uix.button import Button
from kivy.uix.textinput import TextInput
from kivy.uix.spinner import Spinner
from kivy.clock import Clock
from kivy.properties import StringProperty, ListProperty
from kivy.core.window import Window
from kivy.graphics import Color, Rectangle
from datetime import datetime
import math

# Dark theme
Window.clearcolor = (0.04, 0.04, 0.07, 1)

PLANETS = [
    ("Sun", "☉", 280.46646, 36000.76983),
    ("Moon", "☽", 218.3164477, 481267.88123421),
    ("Mercury", "☿", 252.2503235, 149472.67411175),
    ("Venus", "♀", 181.9790995, 58517.81562374),
    ("Mars", "♂", 355.4330000, 19140.2993313),
    ("Jupiter", "♃", 34.351519, 3034.9056606),
    ("Saturn", "♄", 50.077444, 1222.1138488),
    ("Uranus", "♅", 314.055005, 429.8640561),
    ("Neptune", "♆", 304.348665, 219.8833092),
    ("Pluto", "♇", 238.92881, 0.003933),
    ("NorthNode", "☊", 125.044555, -0.0529539),
    ("Chiron", "⚷", 210.0, 0.000123),
]

SIGNS = [
    ("Aries", "♈"), ("Taurus", "♉"), ("Gemini", "♊"),
    ("Cancer", "♋"), ("Leo", "♌"), ("Virgo", "♍"),
    ("Libra", "♎"), ("Scorpio", "♏"), ("Sagittarius", "♐"),
    ("Capricorn", "♑"), ("Aquarius", "♒"), ("Pisces", "♓"),
]

def normalize360(deg):
    d = deg % 360
    if d < 0: d += 360
    return d

def to_julian_day(dt):
    y, m, d = dt.year, dt.month, dt.day
    h = dt.hour + dt.minute/60 + dt.second/3600
    d += h/24
    if m <= 2:
        y -= 1
        m += 12
    A = math.floor(y / 100)
    B = 2 - A + math.floor(A / 4)
    return math.floor(365.25 * (y + 4716)) + math.floor(30.6001 * (m + 1)) + d + B - 1524.5

def compute_longitude(name, T):
    t = T * 100
    if name == "Sun":
        return normalize360(280.46646 + 36000.76983 * T + 0.0003032 * T * T)
    elif name == "Moon":
        L0 = 218.3164477 + 481267.88123421 * T - 0.0015786 * T * T
        Mm = 134.9633964 + 477198.8675055 * T
        D = 297.8501921 + 445267.1114034 * T
        M = 357.5291092 + 35999.0502909 * T
        F = 93.2720950 + 483202.0175233 * T
        lon = L0 + 6.289*math.sin(math.radians(Mm)) + 1.274*math.sin(math.radians(2*D-Mm))
        lon += 0.658*math.sin(math.radians(2*D)) + 0.214*math.sin(math.radians(2*Mm))
        lon -= 0.186*math.sin(math.radians(M)) - 0.114*math.sin(math.radians(2*F))
        return normalize360(lon)
    elif name == "Pluto":
        lon = normalize360(238.92881 + 0.003933 * t)
        lon += 4.0 * math.sin(math.radians(151.0 + 0.0000307 * t))
        return normalize360(lon)
    elif name == "NorthNode":
        return normalize360(125.044555 - 0.0529539 * t)
    elif name == "Chiron":
        return normalize360(210.0 + 0.000123 * t)
    else:
        for pname, sym, ml, mm in PLANETS:
            if pname == name:
                return normalize360(ml + mm * T)
    return 0

def get_sign(lon):
    return SIGNS[int(lon // 30) % 12]

def format_deg(deg):
    d = int(deg)
    m = int((deg - d) * 60)
    s = int(((deg - d) * 60 - m) * 60)
    return d, m, s

class PlanetRow(BoxLayout):
    def __init__(self, planet_data, **kwargs):
        super().__init__(**kwargs)
        self.orientation = 'horizontal'
        self.size_hint_y = None
        self.height = 50
        self.padding = [5, 2]

        name, sym, lon, sign_name, sign_sym, deg_d, deg_m, deg_s, house, motion, speed = planet_data

        bg = (0.08, 0.08, 0.14, 1) if name in ["Sun", "Moon", "Mercury", "Venus", "Mars"] else (0.06, 0.06, 0.10, 1)

        with self.canvas.before:
            Color(*bg)
            self.rect = Rectangle(pos=self.pos, size=self.size)
        self.bind(pos=self._update_rect, size=self._update_rect)

        motion_color = (0.96, 0.45, 0.71, 1) if motion == "℞ R" else (0.18, 0.83, 0.75, 1)

        self.add_widget(Label(text=f"{sym} {name}", size_hint_x=0.25, color=(0.83, 0.66, 0.33, 1), font_size='13sp', bold=True))
        self.add_widget(Label(text=f"{sign_sym} {sign_name}", size_hint_x=0.20, color=(0.91, 0.90, 0.89, 1), font_size='12sp'))
        self.add_widget(Label(text=f"{deg_d}° {deg_m:02d}′", size_hint_x=0.18, color=(0.91, 0.90, 0.89, 1), font_size='12sp'))
        self.add_widget(Label(text=f"H{house}", size_hint_x=0.10, color=(0.83, 0.66, 0.33, 1), font_size='13sp', bold=True))
        self.add_widget(Label(text=motion, size_hint_x=0.15, color=motion_color, font_size='11sp', bold=True))
        self.add_widget(Label(text=f"{speed:.3f}°/d", size_hint_x=0.12, color=(0.55, 0.53, 0.50, 1), font_size='10sp'))

    def _update_rect(self, instance, value):
        self.rect.pos = instance.pos
        self.rect.size = instance.size

class EphemerisApp(App):
    def build(self):
        self.title = "☿ Ephemeris"

        root = BoxLayout(orientation='vertical', padding=10, spacing=5)

        # Header
        header = Label(
            text="[b]☿ EPHEMERIS[/b]
Planetary Positions & Houses",
            markup=True,
            size_hint_y=None,
            height=60,
            color=(0.83, 0.66, 0.33, 1),
            font_size='18sp'
        )
        root.add_widget(header)

        # Controls
        controls = GridLayout(cols=2, size_hint_y=None, height=180, spacing=5)

        controls.add_widget(Label(text="Date (YYYY-MM-DD):", color=(0.55, 0.53, 0.50, 1), font_size='11sp', size_hint_y=None, height=30))
        self.date_input = TextInput(text=datetime.now().strftime("%Y-%m-%d"), multiline=False, font_size='13sp', background_color=(0.1, 0.1, 0.18, 1), foreground_color=(0.91, 0.90, 0.89, 1))
        controls.add_widget(self.date_input)

        controls.add_widget(Label(text="Time (HH:MM:SS):", color=(0.55, 0.53, 0.50, 1), font_size='11sp', size_hint_y=None, height=30))
        self.time_input = TextInput(text=datetime.now().strftime("%H:%M:%S"), multiline=False, font_size='13sp', background_color=(0.1, 0.1, 0.18, 1), foreground_color=(0.91, 0.90, 0.89, 1))
        controls.add_widget(self.time_input)

        controls.add_widget(Label(text="Latitude:", color=(0.55, 0.53, 0.50, 1), font_size='11sp', size_hint_y=None, height=30))
        self.lat_input = TextInput(text="40.7128", multiline=False, font_size='13sp', background_color=(0.1, 0.1, 0.18, 1), foreground_color=(0.91, 0.90, 0.89, 1))
        controls.add_widget(self.lat_input)

        controls.add_widget(Label(text="Longitude:", color=(0.55, 0.53, 0.50, 1), font_size='11sp', size_hint_y=None, height=30))
        self.lon_input = TextInput(text="-74.0060", multiline=False, font_size='13sp', background_color=(0.1, 0.1, 0.18, 1), foreground_color=(0.91, 0.90, 0.89, 1))
        controls.add_widget(self.lon_input)

        root.add_widget(controls)

        # Buttons row
        btn_row = BoxLayout(size_hint_y=None, height=45, spacing=10)

        self.now_btn = Button(text="⏱ NOW", background_color=(0.83, 0.66, 0.33, 1), color=(0.04, 0.04, 0.07, 1), bold=True)
        self.now_btn.bind(on_press=self.set_now)
        btn_row.add_widget(self.now_btn)

        self.calc_btn = Button(text="↻ CALCULATE", background_color=(0.13, 0.13, 0.23, 1), color=(0.83, 0.66, 0.33, 1), bold=True)
        self.calc_btn.bind(on_press=self.calculate)
        btn_row.add_widget(self.calc_btn)

        self.auto_btn = Button(text="▶ AUTO 5s", background_color=(0.13, 0.13, 0.23, 1), color=(0.18, 0.83, 0.75, 1), bold=True)
        self.auto_btn.bind(on_press=self.toggle_auto)
        btn_row.add_widget(self.auto_btn)

        root.add_widget(btn_row)

        # Status
        self.status_label = Label(
            text="Ready",
            size_hint_y=None,
            height=25,
            color=(0.55, 0.53, 0.50, 1),
            font_size='10sp'
        )
        root.add_widget(self.status_label)

        # Table header
        header_row = BoxLayout(orientation='horizontal', size_hint_y=None, height=35, padding=[5, 2])
        with header_row.canvas.before:
            Color(0.1, 0.1, 0.18, 1)
            self.header_rect = Rectangle(pos=header_row.pos, size=header_row.size)
        header_row.bind(pos=self._update_header, size=self._update_header)

        headers = [("Planet", 0.25), ("Sign", 0.20), ("Degree", 0.18), ("H", 0.10), ("Motion", 0.15), ("Speed", 0.12)]
        for h, w in headers:
            header_row.add_widget(Label(text=h, size_hint_x=w, color=(0.83, 0.66, 0.33, 1), font_size='11sp', bold=True))
        root.add_widget(header_row)

        # Scrollable planet list
        self.scroll = ScrollView()
        self.planet_list = GridLayout(cols=1, spacing=2, size_hint_y=None)
        self.planet_list.bind(minimum_height=self.planet_list.setter('height'))
        self.scroll.add_widget(self.planet_list)
        root.add_widget(self.scroll)

        self.auto_refresh = False
        self.clock_event = None

        # Initial calculation
        self.calculate(None)

        return root

    def _update_header(self, instance, value):
        self.header_rect.pos = instance.pos
        self.header_rect.size = instance.size

    def set_now(self, instance):
        now = datetime.now()
        self.date_input.text = now.strftime("%Y-%m-%d")
        self.time_input.text = now.strftime("%H:%M:%S")
        self.calculate(None)

    def toggle_auto(self, instance):
        self.auto_refresh = not self.auto_refresh
        if self.auto_refresh:
            self.auto_btn.text = "⏹ STOP"
            self.auto_btn.color = (0.96, 0.45, 0.71, 1)
            self.clock_event = Clock.schedule_interval(lambda dt: self.set_now(None), 5)
        else:
            self.auto_btn.text = "▶ AUTO 5s"
            self.auto_btn.color = (0.18, 0.83, 0.75, 1)
            if self.clock_event:
                self.clock_event.cancel()
                self.clock_event = None

    def calculate(self, instance):
        try:
            date_str = self.date_input.text
            time_str = self.time_input.text
            dt = datetime.strptime(f"{date_str} {time_str}", "%Y-%m-%d %H:%M:%S")
        except:
            dt = datetime.now()

        jd = to_julian_day(dt)
        T = (jd - 2451545.0) / 36525

        # Compute all planets
        results = []
        for name, sym, ml, mm in PLANETS:
            lon = compute_longitude(name, T)
            sign_name, sign_sym = get_sign(lon)
            deg_d, deg_m, deg_s = format_deg(lon % 30)

            # Speed (approximate)
            dt2 = T + 0.00001
            lon2 = compute_longitude(name, dt2)
            speed = (lon2 - lon) / 0.00001 / 365.25
            if speed > 180: speed -= 360
            if speed < -180: speed += 360

            motion = "℞ R" if speed < 0 else "→ D"

            # House (simplified - just sign-based for now)
            house = int(lon // 30) + 1

            results.append((name, sym, lon, sign_name, sign_sym, deg_d, deg_m, deg_s, house, motion, speed))

        # Update UI
        self.planet_list.clear_widgets()
        for data in results:
            self.planet_list.add_widget(PlanetRow(data))

        self.status_label.text = f"JD {jd:.5f} | {dt.strftime('%Y-%m-%d %H:%M:%S')} UTC"

if __name__ == '__main__':
    EphemerisApp().run()

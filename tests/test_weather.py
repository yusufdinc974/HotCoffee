import json
import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from hub import weather  # noqa: E402

GEO = {"results": [{"name": "Berlin", "country": "Germany", "latitude": 52.5, "longitude": 13.4}]}
NOW = {"current": {"temperature_2m": 3.4, "apparent_temperature": -0.6, "weather_code": 61, "is_day": 0},
       "daily": {"temperature_2m_max": [3.2], "temperature_2m_min": [0.1], "precipitation_probability_max": [85]}}


class WeatherTest(unittest.TestCase):
    def setUp(self):
        self.dir = Path(tempfile.mkdtemp())
        self.asked = []

    def fetch(self, url):
        self.asked.append(url)
        return GEO if "geocoding" in url else NOW

    def test_off_without_a_city(self):
        self.assertIsNone(weather.refresh(self.dir, {}, self.fetch))
        self.assertEqual(self.asked, [])
        self.assertTrue(json.loads((self.dir / "weather.json").read_text())["off"])

    def test_city_is_looked_up_once(self):
        data = weather.refresh(self.dir, {"weather": {"city": "Berlin"}}, self.fetch)
        self.assertEqual((data["temp"], data["low"], data["high"], data["rain"]), (3, 0, 3, 85))
        self.assertEqual(data["words"], "Light rain")
        weather.refresh(self.dir, {"weather": {"city": "Berlin"}}, self.fetch)
        self.assertEqual(sum("geocoding" in u for u in self.asked), 1)
        self.assertIn("name=Berlin", self.asked[0])

    def test_no_answer_keeps_the_last_reading(self):
        weather.refresh(self.dir, {"weather": {"city": "Berlin"}}, self.fetch)

        def down(url):
            raise OSError("offline")
        data = weather.refresh(self.dir, {"weather": {"city": "Berlin"}}, down)
        self.assertEqual(data["temp"], 3)
        self.assertEqual(data["error"], "offline")

    def test_fahrenheit(self):
        weather.refresh(self.dir, {"weather": {"city": "Berlin", "units": "fahrenheit"}}, self.fetch)
        self.assertIn("temperature_unit=fahrenheit", self.asked[-1])


if __name__ == "__main__":
    unittest.main()

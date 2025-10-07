import 'dart:convert';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';

void main() {
  runApp(const WeatherApp());
}

class WeatherApp extends StatelessWidget {
  const WeatherApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Weather Pro',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        primarySwatch: Colors.blue,
        fontFamily: 'Poppins',
        scaffoldBackgroundColor: Colors.transparent,
      ),
      home: const WeatherHome(),
    );
  }
}

class WeatherHome extends StatefulWidget {
  const WeatherHome({super.key});

  @override
  State<WeatherHome> createState() => _WeatherHomeState();
}

class _WeatherHomeState extends State<WeatherHome> with TickerProviderStateMixin {
  final TextEditingController _controller = TextEditingController();
  bool _isLoading = false;
  String? _error;
  Weather? _weather;
  String _selectedTheme = 'blue';
  late AnimationController _fadeController;
  late Animation<double> _fadeAnimation;

  final Map<String, List<Color>> _themes = {
    'blue': [Color(0xFF1E3A8A), Color(0xFF3B82F6), Color(0xFF60A5FA)],
    'purple': [Color(0xFF581C87), Color(0xFF9333EA), Color(0xFFC084FC)],
    'sunset': [Color(0xFFB91C1C), Color(0xFFF97316), Color(0xFFFBBF24)],
    'ocean': [Color(0xFF0E7490), Color(0xFF06B6D4), Color(0xFF22D3EE)],
    'forest': [Color(0xFF065F46), Color(0xFF10B981), Color(0xFF34D399)],
  };

@override
void initState() {
  super.initState();

  _fadeController = AnimationController(
    duration: const Duration(milliseconds: 800),
    vsync: this,
  );

  _fadeAnimation = CurvedAnimation(
    parent: _fadeController,
    curve: Curves.easeInOut,
  );

  _fadeController.forward();
}

  @override
  void dispose() {
    _controller.dispose();
    _fadeController.dispose();
    super.dispose();
  }

  Future<void> _fetchWeather(String city) async {
    if (city.isEmpty) return;

    setState(() {
      _isLoading = true;
      _error = null;
      _weather = null;
    });

    try {
      final geoUrl = Uri.parse(
          'https://geocoding-api.open-meteo.com/v1/search?name=$city&count=1');
      final geoRes = await http.get(geoUrl);

      if (geoRes.statusCode != 200) {
        setState(() => _error = 'Failed to connect to server');
        return;
      }

      final geoData = json.decode(geoRes.body);
      if (geoData['results'] == null || geoData['results'].isEmpty) {
        setState(() => _error = 'City not found. Try another name.');
        return;
      }

      final lat = geoData['results'][0]['latitude'];
      final lon = geoData['results'][0]['longitude'];
      final cityName = geoData['results'][0]['name'];
      final country = geoData['results'][0]['country'] ?? '';

      final weatherUrl = Uri.parse(
          'https://api.open-meteo.com/v1/forecast?latitude=$lat&longitude=$lon&current_weather=true&hourly=temperature_2m,relativehumidity_2m,precipitation_probability&daily=temperature_2m_max,temperature_2m_min,weathercode&timezone=auto');
      final weatherRes = await http.get(weatherUrl);

      if (weatherRes.statusCode == 200) {
        final data = json.decode(weatherRes.body);
        final cw = data['current_weather'];
        final daily = data['daily'];
        final hourly = data['hourly'];

        setState(() {
          _weather = Weather(
            name: cityName,
            country: country,
            temp: (cw['temperature'] as num).toDouble(),
            windSpeed: (cw['windspeed'] as num).toDouble(),
            weatherCode: cw['weathercode'] as int,
            time: cw['time'],
            maxTemp: (daily['temperature_2m_max'][0] as num).toDouble(),
            minTemp: (daily['temperature_2m_min'][0] as num).toDouble(),
            humidity: (hourly['relativehumidity_2m'][0] as num).toInt(),
            precipitation: (hourly['precipitation_probability'][0] as num).toInt(),
          );
          _fadeController.forward(from: 0);
        });
      } else {
        setState(() => _error = 'Failed to fetch weather data');
      }
    } catch (e) {
      setState(() => _error = 'Network error. Please try again.');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  String _getWeatherIcon(int code) {
    if (code == 0) return '☀️';
    if (code <= 3) return '⛅';
    if (code <= 48) return '☁️';
    if (code <= 67) return '🌧️';
    if (code <= 77) return '🌨️';
    if (code <= 82) return '⛈️';
    return '🌤️';
  }

  String _getWeatherDescription(int code) {
    if (code == 0) return 'Clear Sky';
    if (code <= 3) return 'Partly Cloudy';
    if (code <= 48) return 'Cloudy';
    if (code <= 67) return 'Rainy';
    if (code <= 77) return 'Snowy';
    if (code <= 82) return 'Thunderstorm';
    return 'Clear';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: _themes[_selectedTheme]!,
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              _buildHeader(),
              _buildSearchBar(),
              const SizedBox(height: 20),
              Expanded(
                child: _isLoading
                    ? _buildLoading()
                    : _error != null
                        ? _buildError()
                        : _weather == null
                            ? _buildEmptyState()
                            : _buildWeatherContent(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Weather Pro',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Text(
                DateFormat('EEEE, MMMM d').format(DateTime.now()),
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.8),
                  fontSize: 14,
                ),
              ),
            ],
          ),
          _buildThemeSelector(),
        ],
      ),
    );
  }

  Widget _buildThemeSelector() {
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color:Colors.white.withValues(alpha: 0.3)
),
      ),
      child: Row(
        children: _themes.keys.map((theme) {
          return GestureDetector(
            onTap: () => setState(() => _selectedTheme = theme),
            child: Container(
              margin: const EdgeInsets.only(left: 4),
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [_themes[theme]![0], _themes[theme]![1]],
                ),
                shape: BoxShape.circle,
                border: Border.all(
                  color: _selectedTheme == theme
                      ? Colors.white
                      : Colors.transparent,
                  width: 2,
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildSearchBar() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.2)
,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color:Colors.white.withValues(alpha: 0.3)
),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
            child: TextField(
              controller: _controller,
              onSubmitted: _fetchWeather,
              style: TextStyle(color: Colors.white),
              decoration: InputDecoration(
                hintText: 'Search city...',
                hintStyle: TextStyle(color: Colors.white.withValues(alpha: 0.6)
),
                prefixIcon: Icon(Icons.search, color: Colors.white),
                suffixIcon: _controller.text.isNotEmpty
                    ? IconButton(
                        icon: Icon(Icons.clear, color: Colors.white),
                        onPressed: () {
                          _controller.clear();
                          setState(() {
                            _weather = null;
                            _error = null;
                          });
                        },
                      )
                    : null,
                border: InputBorder.none,
                contentPadding: EdgeInsets.all(16),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLoading() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          CircularProgressIndicator(
            valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
            strokeWidth: 3,
          ),
          SizedBox(height: 20),
          Text(
            'Fetching weather data...',
            style: TextStyle(color: Colors.white, fontSize: 16),
          ),
        ],
      ),
    );
  }

  Widget _buildError() {
    return Center(
      child: Container(
        margin: EdgeInsets.all(20),
        padding: EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.2)
,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.white.withValues(alpha: 0.3)
),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.error_outline, size: 60, color: Colors.white),
            SizedBox(height: 16),
            Text(
              _error!,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.w500,
              ),
            ),
            SizedBox(height: 20),
            ElevatedButton(
              onPressed: () => setState(() => _error = null),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: _themes[_selectedTheme]![0],
                padding: EdgeInsets.symmetric(horizontal: 32, vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: Text('Try Again'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.wb_sunny_outlined, size: 100, color: Colors.white.withValues(alpha: 0.5)
),
          SizedBox(height: 20),
          Text(
            'Search for a city',
            style: TextStyle(
              color: Colors.white,
              fontSize: 24,
              fontWeight: FontWeight.bold,
            ),
          ),
          SizedBox(height: 8),
          Text(
            'Get real-time weather information',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.7)
,
              fontSize: 16,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWeatherContent() {
    return FadeTransition(
      opacity: _fadeAnimation,
      child: SingleChildScrollView(
        padding: EdgeInsets.symmetric(horizontal: 20),
        child: Column(
          children: [
            _buildMainWeatherCard(),
            SizedBox(height: 20),
            _buildWeatherDetails(),
            SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  Widget _buildMainWeatherCard() {
    return Container(
      padding: EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: Colors.white.withValues(alpha: 0.3)
),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(30),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _weather!.name,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 32,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          _weather!.country,
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.8)
,
                            fontSize: 16,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    _getWeatherIcon(_weather!.weatherCode),
                    style: TextStyle(fontSize: 64),
                  ),
                ],
              ),
              SizedBox(height: 20),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${_weather!.temp.toInt()}',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 80,
                      fontWeight: FontWeight.bold,
                      height: 0.9,
                    ),
                  ),
                  Text(
                    '°C',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 32,
                      fontWeight: FontWeight.w300,
                    ),
                  ),
                ],
              ),
              Text(
                _getWeatherDescription(_weather!.weatherCode),
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.9)
,
                  fontSize: 20,
                ),
              ),
              SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _buildTempRange('H', _weather!.maxTemp),
                  Container(
                    height: 40,
                    width: 1,
                    color: Colors.white.withValues(alpha: 0.3)
,
                  ),
                  _buildTempRange('L', _weather!.minTemp),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTempRange(String label, double temp) {
    return Column(
      children: [
        Text(
          label,
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.7)
,
            fontSize: 14,
          ),
        ),
        SizedBox(height: 4),
        Text(
          '${temp.toInt()}°',
          style: TextStyle(
            color: Colors.white,
            fontSize: 24,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }

  Widget _buildWeatherDetails() {
    return Row(
      children: [
        Expanded(
          child: _buildDetailCard(
            Icons.water_drop,
            'Humidity',
            '${_weather!.humidity}%',
          ),
        ),
        SizedBox(width: 12),
        Expanded(
          child: _buildDetailCard(
            Icons.air,
            'Wind Speed',
            '${_weather!.windSpeed.toInt()} km/h',
          ),
        ),
      ],
    );
  }

  Widget _buildDetailCard(IconData icon, String label, String value) {
    return Container(
      padding: EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.2)
,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: 0.3)
),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
          child: Column(
            children: [
              Icon(icon, color: Colors.white, size: 32),
              SizedBox(height: 8),
              Text(
                label,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.8)
,
                  fontSize: 12,
                ),
              ),
              SizedBox(height: 4),
              Text(
                value,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class Weather {
  final String name;
  final String country;
  final double temp;
  final double windSpeed;
  final int weatherCode;
  final String time;
  final double maxTemp;
  final double minTemp;
  final int humidity;
  final int precipitation;

  Weather({
    required this.name,
    required this.country,
    required this.temp,
    required this.windSpeed,
    required this.weatherCode,
    required this.time,
    required this.maxTemp,
    required this.minTemp,
    required this.humidity,
    required this.precipitation,
  });
}

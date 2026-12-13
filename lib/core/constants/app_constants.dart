/// App-wide constants mirrored from the Django backend
/// (dermacheckerbd/settings.py, apps/common/services/*).
library;

import 'package:flutter/material.dart';

/// The seven HAM10000 classes in canonical backend order.
const List<String> kHamClasses = [
  'akiec',
  'bcc',
  'bkl',
  'df',
  'mel',
  'nv',
  'vasc',
];

const Map<String, String> kHamClassNames = {
  'akiec': "Actinic Keratoses / Bowen's Disease",
  'bcc': 'Basal Cell Carcinoma',
  'bkl': 'Benign Keratosis-like Lesions',
  'df': 'Dermatofibroma',
  'mel': 'Melanoma',
  'nv': 'Melanocytic Nevi',
  'vasc': 'Vascular Lesions',
};

const Map<String, String> kHamClassCategory = {
  'akiec': 'pre malignant',
  'bcc': 'malignant',
  'bkl': 'benign',
  'df': 'benign',
  'mel': 'malignant',
  'nv': 'benign',
  'vasc': 'benign',
};

/// Category accent colors (website: class-code badges + result banners).
const Map<String, Color> kCategoryColors = {
  'benign': Color(0xFF16A34A),
  'malignant': Color(0xFFDC2626),
  'pre malignant': Color(0xFFF59E0B),
};

/// Chart.js class palette used on the website dashboard pie chart.
const Map<String, Color> kClassChartColors = {
  'akiec': Color(0xFF0F766E),
  'bcc': Color(0xFFE11D48),
  'bkl': Color(0xFFF59E0B),
  'df': Color(0xFF7C3AED),
  'mel': Color(0xFFDC2626),
  'nv': Color(0xFF2563EB),
  'vasc': Color(0xFF0891B2),
};

/// Stability threshold used by the backend reliability service.
const double kStabilityThreshold = 75.0;

/// Multi-image disagreement threshold (below this → significant disagreement).
const double kMultiImageDisagreementThreshold = 66.0;

/// Reliability transforms (backend RELIABILITY_TRANSFORMS default).
const List<String> kReliabilityTransforms = [
  'brightness_up',
  'brightness_down',
  'contrast_up',
  'contrast_down',
  'slight_rotation',
];

const List<String> kSexChoices = [
  '',
  'female',
  'male',
  'other',
  'prefer_not_to_say',
];

const List<int> kDoctorRadiusChoices = [1, 3, 5, 10];

/// Default map center used by the website doctor finder (Dhaka).
const double kDhakaLat = 23.8103;
const double kDhakaLon = 90.4125;
const double kDhakaZoom = 11.0;

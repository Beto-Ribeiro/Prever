import 'package:flutter/material.dart';

// Mapeia a condição climática para um ícone adequado.
//
// Prioridade:
// 1) Se tiver o tipo da condição da Google Weather API (ex: "CLEAR", "RAIN",
//    "THUNDERSTORM") ou código numérico legado da OpenWeatherMap (ex: "800").
// 2) Se tiver o código do ícone/período (ex: "d"/"n" ou "01d"/"10n"), usa o
//    sufixo "n" para diferenciar noite/dia no caso de céu limpo.
// 3) Se nada disso estiver disponível (ex: dados de exemplo/mock), cai no
//    fallback por palavras-chave na descrição em português.
IconData iconeParaClima({String? icone, String? id, String? descricao}) {
  final bool isNoite = icone != null && icone.endsWith('n');
  final String idTrim = (id ?? '').trim();
  final int? codigo = idTrim.isNotEmpty ? int.tryParse(idTrim) : null;

  String familia;

  if (codigo != null) {
    if (codigo >= 200 && codigo <= 232) {
      familia = 'tempestade';
    } else if (codigo >= 300 && codigo <= 321) {
      familia = 'garoa';
    } else if (codigo >= 500 && codigo <= 531) {
      familia = 'chuva';
    } else if (codigo >= 600 && codigo <= 622) {
      familia = 'neve';
    } else if (codigo >= 701 && codigo <= 781) {
      familia = 'atmosfera'; // névoa, neblina, fumaça, poeira, etc.
    } else if (codigo == 800) {
      familia = 'limpo';
    } else if (codigo >= 801 && codigo <= 804) {
      familia = 'nublado';
    } else {
      familia = 'nublado';
    }
  } else if (idTrim.isNotEmpty) {
    final tipo = idTrim.toUpperCase();
    if (tipo.contains('THUNDER')) {
      familia = 'tempestade';
    } else if (tipo.contains('SNOW') || tipo.contains('HAIL')) {
      familia = 'neve';
    } else if (tipo == 'LIGHT_RAIN' ||
        tipo == 'LIGHT_RAIN_SHOWERS' ||
        tipo == 'CHANCE_OF_SHOWERS' ||
        tipo == 'SCATTERED_SHOWERS') {
      familia = 'garoa';
    } else if (tipo.contains('RAIN') || tipo.contains('SHOWER')) {
      familia = 'chuva';
    } else if (tipo == 'WINDY') {
      familia = 'vento';
    } else if (tipo == 'CLEAR' || tipo == 'MOSTLY_CLEAR') {
      familia = 'limpo';
    } else if (tipo == 'PARTLY_CLOUDY' ||
        tipo == 'MOSTLY_CLOUDY' ||
        tipo == 'CLOUDY') {
      familia = 'nublado';
    } else {
      familia = 'nublado';
    }
  } else {
    // Fallback por texto (usado, por exemplo, na previsão de exemplo/mock).
    final texto = (descricao ?? '').toLowerCase();
    if (texto.contains('trovoada') || texto.contains('tempestade')) {
      familia = 'tempestade';
    } else if (texto.contains('garoa')) {
      familia = 'garoa';
    } else if (texto.contains('chuva')) {
      familia = 'chuva';
    } else if (texto.contains('neve')) {
      familia = 'neve';
    } else if (texto.contains('neblina') ||
        texto.contains('névoa') ||
        texto.contains('nevoa') ||
        texto.contains('bruma') ||
        texto.contains('fumaça') ||
        texto.contains('fumaca') ||
        texto.contains('poeira')) {
      familia = 'atmosfera';
    } else if (texto.contains('vento')) {
      familia = 'vento';
    } else if (texto.contains('limpo') ||
        texto.contains('sol') ||
        texto.contains('ensolarado')) {
      familia = 'limpo';
    } else {
      familia = 'nublado';
    }
  }

  switch (familia) {
    case 'tempestade':
      return Icons.flash_on;
    case 'garoa':
      return Icons.grain;
    case 'chuva':
      return Icons.water_drop;
    case 'neve':
      return Icons.ac_unit;
    case 'vento':
      return Icons.air;
    case 'atmosfera':
      return Icons.cloud;
    case 'limpo':
      return isNoite ? Icons.nights_stay : Icons.wb_sunny_outlined;
    case 'nublado':
    default:
      return Icons.cloud_outlined;
  }
}

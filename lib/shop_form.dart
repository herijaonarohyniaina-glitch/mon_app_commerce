import 'dart:io';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:image_picker/image_picker.dart';
import 'package:cloudinary_public/cloudinary_public.dart';
import 'package:flutter/services.dart';

class ShopForm extends StatefulWidget {
  final String? shopId;

  const ShopForm({super.key, this.shopId});

  @override
  _ShopFormState createState() => _ShopFormState();
}

class _ShopFormState extends State<ShopForm> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _locationController = TextEditingController();
  final _hoursController = TextEditingController();
  String _logoUrl = '';
  File? _imageFile;
  String? _selectedCategory;
  bool _isSaving = false;

  final ImagePicker _picker = ImagePicker();
  final cloudinary = CloudinaryPublic('dxnwayryl', 'shop_logos', cache: false);

  final List<String> categories = [
    'Alimentation',
    'Mode',
    'Électronique',
    'Maison & Jardin',
    'Santé & Beauté',
    'Sports & Loisirs',
    'Automobile',
    'Animaux',
    'Livres & Culture',
    'Services',
    'Autre'
  ];

  @override
  void initState() {
    super.initState();
    _loadShop();
  }

  void _loadShop() async {
    if (widget.shopId != null) {
      final doc = await FirebaseFirestore.instance.collection('shops').doc(widget.shopId).get();
      if (doc.exists) {
        final data = doc.data()!;
        if (mounted) {
          setState(() {
            _nameController.text = data['name'] ?? '';
            _descriptionController.text = data['description'] ?? '';
            String cat = data['category'] ?? '';
            _selectedCategory = categories.contains(cat) ? cat : null;
            _logoUrl = data['logoUrl'] ?? '';
            _locationController.text = data['location'] ?? '';
            _hoursController.text = data['hours'] ?? '';
          });
        }
      }
    }
  }

  Future<void> _pickImage() async {
    final pickedFile = await _picker.pickImage(source: ImageSource.gallery);
    if (pickedFile != null) {
      setState(() {
        _imageFile = File(pickedFile.path);
      });
    }
  }

  void _pickHours() async {
    TimeOfDay? opening = await showTimePicker(context: context, initialTime: TimeOfDay.now());
    if (opening != null) {
      TimeOfDay? closing = await showTimePicker(context: context, initialTime: opening);
      if (closing != null) {
        setState(() {
          _hoursController.text = '${opening.format(context)} - ${closing.format(context)}';
        });
      }
    }
  }

  Future<String?> _uploadImage() async {
    if (_imageFile == null) return null;
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return null;

    try {
      CloudinaryResponse response = await cloudinary.uploadFile(
        CloudinaryFile.fromFile(_imageFile!.path, resourceType: CloudinaryResourceType.Image),
      );
      return response.secureUrl;
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Erreur upload image: $e')));
      }
      return null;
    }
  }

  String _formatName(String input) {
    if (input.isEmpty) return '';
    final words = input.split(' ');
    final formattedWords = words.map((word) {
      if (word.isEmpty) return '';
      String first = word.substring(0, 1).toUpperCase();
      String rest = word.substring(1).toLowerCase();
      return first + rest;
    });
    return formattedWords.join(' ');
  }

  void _onNameChanged(String val) {
    final formatted = _formatName(val);
    if (formatted != _nameController.text) {
      _nameController.value = TextEditingValue(
        text: formatted,
        selection: TextSelection.collapsed(offset: formatted.length),
      );
    }
  }

  void _saveShop() async {
    if (!_formKey.currentState!.validate()) return;
    _formKey.currentState!.save();

    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Confirmer'),
        content: Text('Sauvegarder les modifications ?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text('Annuler')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: Text('Sauvegarder')),
        ],
      ),
    );
    if (confirm != true) return;

    setState(() => _isSaving = true);

    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        String imageUrl = _logoUrl;
        if (_imageFile != null) {
          String? uploaded = await _uploadImage();
          if (uploaded != null) {
            imageUrl = uploaded;
          }
        }

        final docRef = widget.shopId != null ? FirebaseFirestore.instance.collection('shops').doc(widget.shopId) : FirebaseFirestore.instance.collection('shops').doc();
        await docRef.set({
          'name': _nameController.text,
          'description': _descriptionController.text,
          'category': _selectedCategory,
          'logoUrl': imageUrl,
          'location': _locationController.text,
          'hours': _hoursController.text,
          'ownerId': user.uid,
        });

        if (mounted) {
          showDialog(
            context: context,
            barrierDismissible: false,
            builder: (BuildContext context) {
              Future.delayed(Duration(seconds: 3), () {
                if (Navigator.of(context).canPop()) {
                  Navigator.of(context).pop(); 
                  Navigator.of(context).pop(); 
                }
              });

              return AlertDialog(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                content: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircularProgressIndicator(color: Colors.green),
                    SizedBox(height: 20),
                    Text(widget.shopId != null ? 'Boutique modifiée avec succès!' : 'Boutique ajoutée avec succès!', style: TextStyle(fontSize: 16), textAlign: TextAlign.center),
                  ],
                ),
              );
            },
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Erreur lors de la sauvegarde: $e')));
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    _locationController.dispose();
    _hoursController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        SingleChildScrollView(
          padding: EdgeInsets.all(16.0),
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.store, size: 80, color: Colors.blue),
                SizedBox(height: 20),
                Text(
                  widget.shopId != null ? 'Modifier Boutique' : 'Ajouter Boutique',
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                ),
                SizedBox(height: 20),
                GestureDetector(
                  onTap: _isSaving ? null : _pickImage,
                  child: CircleAvatar(
                    radius: 50,
                    backgroundImage: _imageFile != null ? FileImage(_imageFile!) : (_logoUrl.isNotEmpty ? NetworkImage(_logoUrl) : null),
                    child: _imageFile == null && _logoUrl.isEmpty ? Icon(Icons.camera_alt, size: 50, color: Colors.grey) : null,
                  ),
                ),
                SizedBox(height: 10),
                Text('Appuyez pour changer le logo', style: TextStyle(color: Colors.grey)),
                SizedBox(height: 20),
                TextFormField(
                  controller: _nameController,
                  enabled: !_isSaving,
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp('[A-Za-zèé ]')),
                  ],
                  onChanged: _onNameChanged,
                  decoration: InputDecoration(
                    labelText: 'Nom de la boutique',
                    prefixIcon: Icon(Icons.business),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  validator: (value) => value!.isEmpty ? 'Requis' : null,
                ),
                SizedBox(height: 16),
                TextFormField(
                  controller: _descriptionController,
                  enabled: !_isSaving,
                  decoration: InputDecoration(
                    labelText: 'Description',
                    prefixIcon: Icon(Icons.description),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                ),
                SizedBox(height: 16),
                DropdownButtonFormField<String>(
                  value: _selectedCategory,
                  items: categories.map((cat) => DropdownMenuItem(value: cat, child: Text(cat))).toList(),
                  onChanged: _isSaving ? null : (value) => setState(() => _selectedCategory = value),
                  decoration: InputDecoration(
                    labelText: 'Catégorie',
                    prefixIcon: Icon(Icons.category),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  validator: (value) => value == null || value.isEmpty ? 'Requis' : null,
                ),
                SizedBox(height: 16),
                TextFormField(
                  controller: _locationController,
                  enabled: !_isSaving,
                  decoration: InputDecoration(
                    labelText: 'Localisation',
                    prefixIcon: Icon(Icons.location_on),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                ),
                SizedBox(height: 16),
                TextFormField(
                  controller: _hoursController,
                  enabled: !_isSaving,
                  readOnly: true,
                  onTap: _isSaving ? null : _pickHours,
                  decoration: InputDecoration(
                    labelText: 'Horaires',
                    prefixIcon: Icon(Icons.schedule),
                    suffixIcon: Icon(Icons.access_time),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  validator: (value) => value!.isEmpty ? 'Requis' : null,
                ),
                SizedBox(height: 20),
                Column(
                  children: [
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: _isSaving ? null : _saveShop,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.blue,
                          padding: EdgeInsets.symmetric(vertical: 15),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        child: Text('Sauvegarder', style: TextStyle(fontSize: 16, color: Colors.white)),
                      ),
                    ),
                    SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: _isSaving ? null : () => Navigator.of(context).pop(),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.red,
                          padding: EdgeInsets.symmetric(vertical: 15),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        child: Text('Annuler', style: TextStyle(fontSize: 16, color: Colors.white)),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        if (_isSaving)
          Container(
            color: Colors.black54,
            child: Center(
              child: CircularProgressIndicator(),
            ),
          ),
      ],
    );
  }
}
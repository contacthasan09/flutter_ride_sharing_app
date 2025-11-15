import 'dart:async';
import 'package:flutter/material.dart';

class LocationSearchDialog extends StatefulWidget {
  final Function(Map<String, dynamic>) onPlaceSelected;
  final Future<List<dynamic>> Function(String) searchAutocomplete;
  final List<Map<String, dynamic>> recentSearches;

  const LocationSearchDialog({
    required this.onPlaceSelected,
    required this.searchAutocomplete,
    required this.recentSearches,
  });

  @override
  _LocationSearchDialogState createState() => _LocationSearchDialogState();
}

class _LocationSearchDialogState extends State<LocationSearchDialog> {
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  List<dynamic> _searchResults = [];
  bool _isSearching = false;
  bool _searchError = false;
  String _errorMessage = '';
  Timer? _debounceTimer;

  @override
  void initState() {
    super.initState();
    print('🔍 LocationSearchDialog initialized');
    _searchFocusNode.requestFocus();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _searchResults = widget.recentSearches;
      print('📝 Recent searches loaded: ${widget.recentSearches.length} items');
    });
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _searchController.dispose();
    _searchFocusNode.dispose();
    print('🔍 LocationSearchDialog disposed');
    super.dispose();
  }

  void _performSearch(String query) {
    _debounceTimer?.cancel();
    
    print('🔍 Search query: "$query"');
    
    if (query.isEmpty) {
      print('📝 Showing recent searches (query empty)');
      setState(() {
        _searchResults = widget.recentSearches;
        _isSearching = false;
        _searchError = false;
      });
      return;
    }

    print('🔄 Starting search for: "$query"');
    setState(() {
      _isSearching = true;
      _searchError = false;
    });

    _debounceTimer = Timer(const Duration(milliseconds: 500), () async {
      try {
        print('🚀 Calling searchAutocomplete API for: "$query"');
        final results = await widget.searchAutocomplete(query);
        print('✅ Search results received: ${results.length} items');
        
        setState(() {
          _searchResults = results;
          _isSearching = false;
          _searchError = results.isEmpty && query.length >= 2;
          _errorMessage = results.isEmpty ? 'No results found' : '';
        });
      } catch (e) {
        print('❌ Search error: $e');
        print('📋 Error type: ${e.runtimeType}');
        setState(() {
          _searchResults = [];
          _isSearching = false;
          _searchError = true;
          _errorMessage = 'Search temporarily unavailable';
        });
      }
    });
  }

  void _clearSearch() {
    print('🗑️ Clearing search');
    _searchController.clear();
    setState(() {
      _searchResults = widget.recentSearches;
      _isSearching = false;
      _searchError = false;
    });
    _searchFocusNode.requestFocus();
  }

  void _onPlaceSelected(Map<String, dynamic> place) {
    print('📍 Place selected:');
    print('   - Display Name: ${place['display_name']}');
    print('   - Name: ${place['name']}');
    print('   - Address: ${place['address']}');
    print('   - Latitude: ${place['lat']}');
    print('   - Longitude: ${place['lon']}');
    print('   - All keys: ${place.keys.join(', ')}');
    
    try {
      print('🚀 Calling onPlaceSelected callback');
      widget.onPlaceSelected(place);
      print('✅ Callback executed successfully');
      
      print('🔙 Closing dialog');
      Navigator.pop(context);
      print('✅ Dialog closed successfully');
    } catch (e) {
      print('❌ Error in onPlaceSelected: $e');
      print('📋 Error type: ${e.runtimeType}');
      print('📋 Stack trace: ${e.toString()}');
      
      // Show error dialog instead of crashing
      _showErrorDialog(e.toString());
    }
  }

  void _showErrorDialog(String error) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Error'),
        content: Text('Failed to select location: $error'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('OK'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    print('🔍 Building LocationSearchDialog');
    
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 1,
        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: Colors.black),
          onPressed: () {
            print('🔙 Back button pressed');
            Navigator.pop(context);
          },
        ),
        title: Container(
          height: 40,
          decoration: BoxDecoration(
            color: Colors.grey.shade100,
            borderRadius: BorderRadius.circular(20),
          ),
          child: TextField(
            controller: _searchController,
            focusNode: _searchFocusNode,
            decoration: InputDecoration(
              hintText: 'Search for a place...',
              border: InputBorder.none,
              contentPadding: EdgeInsets.symmetric(horizontal: 16),
              suffixIcon: _searchController.text.isNotEmpty
                  ? IconButton(
                      icon: Icon(Icons.clear, size: 20),
                      onPressed: _clearSearch,
                    )
                  : null,
            ),
            style: TextStyle(fontSize: 16),
            onChanged: _performSearch,
          ),
        ),
      ),
      body: _buildContent(),
    );
  }

  Widget _buildContent() {
    print('📱 Building content:');
    print('   - Searching: $_isSearching');
    print('   - Error: $_searchError');
    print('   - Query: "${_searchController.text}"');
    print('   - Results: ${_searchResults.length} items');

    if (_searchError) {
      print('❌ Showing error state');
      return _buildErrorState();
    }

    if (_isSearching) {
      print('🔄 Showing loading state');
      return _buildLoadingState();
    }

    if (_searchController.text.isEmpty && _searchResults.isEmpty) {
      print('📝 Showing empty recent searches');
      return _buildEmptyRecentSearches();
    }

    if (_searchController.text.isNotEmpty && _searchResults.isEmpty) {
      print('🔍 Showing no results state');
      return _buildNoResultsState();
    }

    print('📋 Showing results list with ${_searchResults.length} items');
    return _buildResultsList();
  }

  Widget _buildRecentSearches() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Text(
            'Recent Searches',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: Colors.grey.shade700,
            ),
          ),
        ),
        Expanded(
          child: widget.recentSearches.isEmpty
              ? _buildEmptyRecentSearches()
              : ListView.builder(
                  itemCount: widget.recentSearches.length,
                  itemBuilder: (context, index) {
                    final place = widget.recentSearches[index];
                    return _buildResultItem(place, isRecent: true);
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildEmptyRecentSearches() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.history, size: 64, color: Colors.grey.shade300),
          SizedBox(height: 16),
          Text(
            'No recent searches',
            style: TextStyle(color: Colors.grey.shade600, fontSize: 16),
          ),
        ],
      ),
    );
  }

  Widget _buildLoadingState() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircularProgressIndicator(),
          SizedBox(height: 16),
          Text('Searching...', style: TextStyle(color: Colors.grey)),
        ],
      ),
    );
  }

  Widget _buildNoResultsState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.search_off, size: 64, color: Colors.grey.shade300),
          SizedBox(height: 16),
          Text(
            'No locations found',
            style: TextStyle(color: Colors.grey.shade600, fontSize: 16),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.wifi_off, size: 64, color: Colors.orange.shade300),
          SizedBox(height: 16),
          Text(
            'Search unavailable',
            style: TextStyle(color: Colors.grey.shade600, fontSize: 16),
          ),
          SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 40),
            child: Text(
              _errorMessage.isEmpty 
                  ? 'Please check your connection and try again'
                  : _errorMessage,
              style: TextStyle(color: Colors.grey.shade500, fontSize: 14),
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildResultsList() {
    return ListView.separated(
      padding: EdgeInsets.zero,
      itemCount: _searchResults.length,
      separatorBuilder: (context, index) => Divider(height: 1, color: Colors.grey.shade200),
      itemBuilder: (context, index) {
        final place = _searchResults[index];
        print('🏗️ Building result item $index: ${place.toString()}');
        return _buildResultItem(place);
      },
    );
  }

  Widget _buildResultItem(dynamic place, {bool isRecent = false}) {
    print('🔧 Building individual result item:');
    
    final Map<String, dynamic> placeMap;
    if (place is Map<String, dynamic>) {
      placeMap = place;
      print('   ✅ Place is Map with keys: ${place.keys.join(', ')}');
    } else {
      placeMap = {'display_name': 'Unknown location', 'address': ''};
      print('   ⚠️ Place is not Map, type: ${place.runtimeType}');
    }
    
    final displayName = placeMap['display_name']?.toString() ?? 
                       placeMap['name']?.toString() ?? 
                       'Unknown location';
    final address = placeMap['address']?.toString() ?? '';
    
    print('   📍 Display Name: $displayName');
    print('   🏠 Address: $address');
    print('   📌 Is Recent: $isRecent');

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          print('👆 Result item tapped');
          _onPlaceSelected(placeMap);
        },
        child: Container(
          padding: const EdgeInsets.all(16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: isRecent ? Colors.grey.shade100 : Colors.blue.shade50,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Icon(
                  isRecent ? Icons.history : Icons.location_on,
                  color: isRecent ? Colors.grey.shade600 : Colors.blue.shade600,
                  size: 20,
                ),
              ),
              SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      displayName,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                        color: Colors.black87,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (address.isNotEmpty) ...[
                      SizedBox(height: 4),
                      Text(
                        address,
                        style: TextStyle(fontSize: 14, color: Colors.grey.shade600),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
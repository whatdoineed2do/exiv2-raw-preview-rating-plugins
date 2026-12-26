ACLOCAL_AMFLAGS = ${ACLOCAL_FLAGS}

AM_CXXFLAGS = $(EXIV_CFLAGS) $(PEAS_CFLAGS) -fPIC -I$(top_srcdir)

noinst_LIBRARIES = libexiv2-ratings-utils.a

libexiv2_ratings_utils_a_CPPFLAGS = $(AM_CPPFLAGS)
libexiv2_ratings_utils_a_CFLAGS = $(AM_CXXFLAGS)
libexiv2_ratings_utils_a_SOURCES = ExifProxy.cc DbgHlpr.cc

check_PROGRAMS = test_exif_proxy
TESTS = test_exif_proxy.sh
EXTRA_DIST = test_exif_proxy.sh

test_exif_proxy_SOURCES = test_exif_proxy.cc
test_exif_proxy_CPPFLAGS = $(AM_CPPFLAGS) -I$(srcdir)
test_exif_proxy_CXXFLAGS = $(AM_CXXFLAGS)
test_exif_proxy_LDADD = libexiv2-ratings-utils.a $(EXIV_LIBS) $(PEAS_LIBS)

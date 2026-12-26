#include "ExifProxy.h"

#include <glib.h>
#include <array>
#include <algorithm>
#include <optional>


const std::string  ExifProxy::_XMPKEY { "Xmp.xmp.Rating" };

// Helper: resolve NX Studio / XMP rating across duplicate Xmp.xmp.Rating entries.
// Returns:
//   -1 : unset / NX Studio reset sentinel (-1)
//    0..5 : effective rating
int  ExifProxy::_resolveRating(const Exiv2::XmpData& xmpData, bool* hasConflict)
{
    bool found = false;
    bool conflict = false;
    long chosen = -1;
    std::optional<long> firstVal;

    for (auto it = xmpData.begin(); it != xmpData.end(); ++it) {
        if (it->key() != ExifProxy::_XMPKEY) {
            continue;
        }
#if EXIV2_VERSION >= EXIV2_MAKE_VERSION(0,28,0)
        const long val = it->toInt64();
#else
        const long val = it->toLong();
#endif
        if (!firstVal.has_value()) {
            firstVal = val;
        } else if (*firstVal != val) {
            conflict = true;
        }

        // Prefer the latest NX Studio write; treat negative (-1) as reset/unset
        found = true;
        chosen = val;
    }

    if (hasConflict) {
        *hasConflict = conflict;
    }
    if (!found || chosen < 0) {
        return -1;
    }
    return static_cast<int>(std::min<long>(chosen, 5));
}

void ExifProxy::_eraseAllRatings(Exiv2::XmpData& data_)
{
    auto it = data_.begin();
    while (it != data_.end()) {
        if (it->key() == ExifProxy::_XMPKEY) {
            it = data_.erase(it);
        } else {
            ++it;
        }
    }
}

std::ostream&  operator<<(std::ostream& os_, const Exiv2::XmpData& data_)
{
    std::for_each(data_.begin(), data_.end(), [&os_](const auto& e) {
        os_ << "{ " << e.key() << " " << e.typeName() << " " << e.count() << " " << e.value() << " }";
    });

    return os_;
}

ExifProxy::ExifProxy(const char* logdomain_) : _logdomain(logdomain_), _mtime(0), _xmp(NULL), _xmpkpos(NULL)
{
#ifdef EOG_PLUGIN_XMP_INIT_LOCK
    // not thread safe!!!!  need to initialize XMPtoolkit
    Exiv2::XmpParser::initialize(_XmpLock::lockUnlock, &_xmplock);
#endif
#if EXIV2_VERSION >= EXIV2_MAKE_VERSION(0,27,4)
    Exiv2::enableBMFF();
#endif
}

ExifProxy&  ExifProxy::ref(const char* fpath_)
{
    if ( fpath_ == NULL) {
	_clear();
	return *this;
    }

    if (strcmp(fpath_, _file.c_str()) == 0) {
	return *this;
    }
    struct stat  st;
    memset(&st, 0, sizeof(st));
    if (stat(fpath_, &st) < 0) {
	_clear();
	return *this;
    }

    _clear();
    _mtime = st.st_mtime;

    _file = fpath_;
    try
    {
	_img = Exiv2::ImageFactory::open(fpath_);
	_img->readMetadata();

	Exiv2::XmpData&  xmpData = _img->xmpData();
	bool  found = false;
	bool  conflict = false;
	const int  resolved = ExifProxy::_resolveRating(xmpData, &conflict);
	Exiv2::XmpData::iterator  kpos = xmpData.findKey(Exiv2::XmpKey(ExifProxy::_XMPKEY));
	if (!xmpData.empty() || found) {
	    _xmp = &xmpData;
	    _xmpkpos = kpos;
	}
	if (conflict) {
	    g_log(_logdomain.c_str(), G_LOG_LEVEL_WARNING,
		  "%s: conflicting %s values -> resolved to %d",
		  fpath_, ExifProxy::_XMPKEY.c_str(), resolved);
	}
    }
#if EXIV2_VERSION >= EXIV2_MAKE_VERSION(0,28,0)
    catch(Exiv2::Error & e) {
	switch (e.code())
	{
	    case Exiv2::ErrorCode::kerDataSourceOpenFailed:
	    case Exiv2::ErrorCode::kerFileContainsUnknownImageType:
	    case Exiv2::ErrorCode::kerUnsupportedImageType:
	        break;
#else
    catch(Exiv2::AnyError & e) {
	switch (e.code())
	{
	    case Exiv2::kerDataSourceOpenFailed:
	    case Exiv2::kerFileContainsUnknownImageType:
	    case Exiv2::kerUnsupportedImageType:
	        break;
#endif

	    default:
	        g_log(_logdomain.c_str(), G_LOG_LEVEL_WARNING, "%s: failed to set XMP rating - (%d) %s", fpath_, (int)e.code(), e.what());
	}
    }

    return *this;
}

const char*  ExifProxy::rating()
{
    if (_img.get() == 0) {
        return nullptr;
    }

    static constexpr const char*  SOLID_STAR = "\xE2\x98\x85"; // U+2605 ★
    static constexpr const char*  OPEN_STAR  = "\xE2\x98\x86"; // U+2606 ☆

    int  stars = 0;
    if (_xmp != NULL) {
        const int resolved = ExifProxy::_resolveRating(*_xmp);
        if (resolved > 0) {
            stars = std::min(resolved, ExifProxy::RATING_MAX);
        }
    }

    _rating.clear();
    _rating.reserve(ExifProxy::RATING_MAX_LEN);
    for (int i=0; i<ExifProxy::RATING_MAX; ++i) {
        _rating += (i < stars) ? SOLID_STAR : OPEN_STAR;
    }

    return _rating.c_str();
}

bool  ExifProxy::rate(unsigned short r_)
{
    return rate([r_] {
        switch (r_) {
	    case 1: return ExifProxy::Rating::ONE;
	    case 2: return ExifProxy::Rating::TWO;
	    case 3: return ExifProxy::Rating::THREE;
	    case 4: return ExifProxy::Rating::FOUR;
	    case 5: return ExifProxy::Rating::FIVE;
	    case 0:
	    default:
		return ExifProxy::Rating::UNSET;
	}
    }());
}

bool ExifProxy::rate(const ExifProxy::Rating r_)
{
    bool  flipped = false;
    if (_img.get() == 0) {
	return flipped;
    }

    const std::string  ratingStr = [r_] {
        switch (r_) {
	    case ExifProxy::Rating::ONE:   return std::string("1");
	    case ExifProxy::Rating::TWO:   return std::string("2");
	    case ExifProxy::Rating::THREE: return std::string("3");
	    case ExifProxy::Rating::FOUR:  return std::string("4");
	    case ExifProxy::Rating::FIVE:  return std::string("5");

	    case ExifProxy::Rating::UNSET:
	    default:
		return std::string();
	}
    }();

    try
    {
	std::string  before;
	bool  hadRating = false;
	if (_xmp == NULL)
	{
	    _xmp = &_img->xmpData();
	}

	const int  prevResolved = ExifProxy::_resolveRating(*_xmp, &hadRating);
	before = (prevResolved < 0) ? std::string() : std::to_string(prevResolved);

	if (r_ == ExifProxy::Rating::UNSET)
	{
	    if (!hadRating && prevResolved < 0) {
		g_log(_logdomain.c_str(), G_LOG_LEVEL_DEBUG, "%s: requested rating  <> -> %d ignored",  _file.c_str(), static_cast<int>(r_));
	    }
	    else {
		g_log(_logdomain.c_str(), G_LOG_LEVEL_DEBUG, "%s: requested rating  %s -> %d removing",  _file.c_str(), before.c_str(), static_cast<int>(r_));

		ExifProxy::_eraseAllRatings(*_xmp);
		_xmpkpos = _xmp->end();

		_img->clearXmpPacket();
		_img->writeXmpFromPacket(false);
	    }
	}
	else if (!hadRating || _xmpkpos == _xmp->end())
	{
	    g_log(_logdomain.c_str(), G_LOG_LEVEL_DEBUG, "%s: requested rating  %s -> %d",  _file.c_str(), before.c_str(), static_cast<int>(r_));

	    ExifProxy::_eraseAllRatings(*_xmp);
	    (*_xmp)[ExifProxy::_XMPKEY] = Exiv2::XmpTextValue(ratingStr);
	    _xmpkpos = _xmp->findKey(Exiv2::XmpKey(ExifProxy::_XMPKEY));
	}
	else
	{
	    if (prevResolved == static_cast<int>(r_)) {
		g_log(_logdomain.c_str(), G_LOG_LEVEL_DEBUG, "%s: requested rating  %s -> %d ignored",  _file.c_str(), before.c_str(), static_cast<int>(r_));
	    }
	    else {
		g_log(_logdomain.c_str(), G_LOG_LEVEL_DEBUG, "%s: requested rating  %s -> %d updating",  _file.c_str(), before.c_str(), static_cast<int>(r_));

		ExifProxy::_eraseAllRatings(*_xmp);
		(*_xmp)[ExifProxy::_XMPKEY] = Exiv2::XmpTextValue(ratingStr);
		_xmpkpos = _xmp->findKey(Exiv2::XmpKey(ExifProxy::_XMPKEY));
	    }
	}

	_img->writeMetadata();

	flipped = true;

	struct utimbuf  tmput;
	memset(&tmput, 0, sizeof(tmput));
	tmput.modtime = _mtime;
	utime(_file.c_str(), &tmput);

	ExifProxy::History::iterator  h =
	    std::find_if( _history.begin(), _history.end(), [this](const auto& e){
		return e.f == _file;
	    });

	if (h == _history.end()) {
	    _history.push_back(ExifProxy::HistoryEvnt(_file, _img->exifData(), before, ratingStr));
	}
	else {
	    const std::string&  latestRating = ratingStr;
	    if (h->rating == latestRating ) {
	        _history.erase(h);
	    }
	    else {
		if (r_ == ExifProxy::Rating::UNSET) {
		    h->finalRating.clear();
		}
		else {
		    h->finalRating = latestRating;
		}
	    }
	}
    }
    catch (const std::exception& ex)
    {
	g_log(_logdomain.c_str(), G_LOG_LEVEL_WARNING, "%s: failed to update XMP rating - %s", _file.c_str(), ex.what());
	flipped = false;
    }
    return flipped;
}

bool  ExifProxy::fliprating()
{
    bool  flipped = false;
    if (_img.get() == 0) {
	return flipped;
    }

    try
    {
	const int  resolved = (_xmp != NULL) ? ExifProxy::_resolveRating(*_xmp) : -1;
	return rate(
	    (resolved <= 0) ? ExifProxy::Rating::FIVE :
		ExifProxy::Rating::UNSET);
    }
    catch (const std::exception& ex)
    {
	g_log(_logdomain.c_str(), G_LOG_LEVEL_WARNING, "%s: failed to flip XMP rating - %s", _file.c_str(), ex.what());
    }
    return false;
}

void  ExifProxy::_clear()
{
    _xmp = NULL;
    _file.clear();
    _img.reset();
    _mtime = 0;
    _rating.clear();
    if (_xmp != NULL) {
	_xmpkpos = _xmp->end();
    }
}

std::ostream&  operator<<(std::ostream& os_, const ExifProxy& obj_)
{
    os_ << obj_._file;
    if (obj_._xmp == NULL) {
        return os_ << " [ <nil> ]";
    }
    return os_ << " [ " << *obj_._xmp << " ]";
}

std::ostream&  operator<<(std::ostream& os_, const ExifProxy::HistoryEvnt& obj_)
{
    struct _ETag {
        const Exiv2::ExifKey  tag;
        const char*  prfx;

        _ETag(const Exiv2::ExifKey&  tag_, const char* prfx_) : tag(tag_), prfx(prfx_) { }
    };
    const std::array  etags {
        _ETag(Exiv2::ExifKey("Exif.Image.Model"), ""),
        _ETag(Exiv2::ExifKey("Exif.Photo.DateTimeOriginal"), ""),
        _ETag(Exiv2::ExifKey("Exif.Photo.ExposureTime"), ""),
        _ETag(Exiv2::ExifKey("Exif.Photo.FNumber"), ""),
        _ETag(Exiv2::ExifKey("Exif.Photo.ISOSpeedRatings"), "ISO")
    };

    os_ << (obj_.finalRating.empty() || obj_.finalRating == "0" ? "---" :  "+++") << " { " << obj_.rating << " -> " << obj_.finalRating << " }" << ' ' << obj_.f << " : { ";

    std::for_each(etags.begin(), etags.end(), [&os_, &obj_](const auto& t_) {
        Exiv2::ExifData::const_iterator  e = obj_.exif.findKey(t_.tag);
        if (e == obj_.exif.end()) {
            return;
        }

        os_ << " " << t_.prfx << *e;
    });
    os_ << '}';

    return os_;
}
